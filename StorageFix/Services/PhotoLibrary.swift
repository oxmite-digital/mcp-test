import Observation
import Photos
import PhotosUI
import StorageFixCore
import UIKit

/// PhotoKit access for Quick Clean only. Nothing is downloaded from iCloud or uploaded.
@MainActor @Observable
final class PhotoLibrary: NSObject, PHPhotoLibraryChangeObserver {
    private(set) var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    private(set) var items: [MediaItem] = []
    private(set) var isLoading = false
    private(set) var isMeasuring = false
    private var sizes: [String: Int64] = [:]
    private var measureTask: Task<Void, Never>?
    private var observing = false

    /// Raw value of PHAssetMediaSubtype.videoScreenRecording, so older SDKs still build.
    nonisolated static let screenRecording = PHAssetMediaSubtype(rawValue: 1 << 19)

    var hasAccess: Bool { status == .authorized || status == .limited }

    func requestAccess() async {
        status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        await reload()
    }

    func reload() async {
        status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard hasAccess else {
            items = []
            return
        }
        if !observing {
            PHPhotoLibrary.shared().register(self)
            observing = true
        }
        isLoading = true
        var fetched = await Task.detached { Self.fetchItems() }.value
        for index in fetched.indices { fetched[index].byteSize = sizes[fetched[index].id] }
        items = fetched
        isLoading = false
        measureVideos()
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in await self.reload() }
    }

    nonisolated private static func fetchItems() -> [MediaItem] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(
            format: "mediaType == %d OR (mediaType == %d AND (mediaSubtypes & %d) != 0)",
            PHAssetMediaType.video.rawValue, PHAssetMediaType.image.rawValue,
            PHAssetMediaSubtype.photoScreenshot.rawValue)
        var result: [MediaItem] = []
        PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
            result.append(MediaItem(
                id: asset.localIdentifier,
                isVideo: asset.mediaType == .video,
                isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot),
                isScreenRecording: asset.mediaSubtypes.contains(screenRecording),
                isFavorite: asset.isFavorite,
                created: asset.creationDate,
                duration: asset.duration,
                pixelWidth: asset.pixelWidth,
                pixelHeight: asset.pixelHeight))
        }
        return result
    }

    /// Lazy, cancellable size check of local videos.
    private func measureVideos() {
        measureTask?.cancel()
        let pending = items.filter { $0.isVideo && sizes[$0.id] == nil }.map(\.id)
        isMeasuring = !pending.isEmpty
        measureTask = Task {
            await measure(pending)
            if !Task.isCancelled { isMeasuring = false }
        }
    }

    func measure(_ ids: [String]) async {
        for id in ids {
            if Task.isCancelled { return }
            guard sizes[id] == nil, let asset = Self.asset(id), let size = await Self.byteSize(asset) else { continue }
            sizes[id] = size
            if let index = items.firstIndex(where: { $0.id == id }) { items[index].byteSize = size }
        }
    }

    func stopMeasuring() {
        measureTask?.cancel()
        isMeasuring = false
    }

    nonisolated static func asset(_ id: String) -> PHAsset? {
        PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
    }

    private final class RequestBox: @unchecked Sendable {
        var id: PHAssetResourceDataRequestID?
        var total: Int64 = 0
    }

    nonisolated private static func byteSize(_ asset: PHAsset) async -> Int64? {
        guard let resource = PHAssetResource.assetResources(for: asset)
            .first(where: { $0.type == .video || $0.type == .photo }) else { return nil }
        let box = RequestBox()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let options = PHAssetResourceRequestOptions()
                options.isNetworkAccessAllowed = false
                box.id = PHAssetResourceManager.default().requestData(
                    for: resource, options: options,
                    dataReceivedHandler: { box.total += Int64($0.count) },
                    completionHandler: { error in continuation.resume(returning: error == nil ? box.total : nil) })
            }
        } onCancel: {
            if let id = box.id { PHAssetResourceManager.default().cancelDataRequest(id) }
        }
    }

    enum DeleteOutcome {
        case finished(stillPresent: Set<String>)
        case cancelled
        case failed(String)
    }

    /// iOS shows its own confirmation. The outcome is reconciled against the library.
    func delete(_ ids: Set<String>) async -> DeleteOutcome {
        stopMeasuring()
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: Array(ids), options: nil)
        guard assets.count > 0 else { return .failed("Those items are no longer available.") }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            }
        } catch {
            await reload()
            if (error as? PHPhotosError)?.code == .userCancelled { return .cancelled }
            return .failed(error.localizedDescription)
        }
        var remaining = Set<String>()
        PHAsset.fetchAssets(withLocalIdentifiers: Array(ids), options: nil).enumerateObjects { asset, _, _ in
            remaining.insert(asset.localIdentifier)
        }
        await reload()
        return .finished(stillPresent: remaining)
    }

    func manageLimitedSelection() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var controller = scene?.keyWindow?.rootViewController
        while let presented = controller?.presentedViewController { controller = presented }
        if let controller { PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller) }
    }
}
