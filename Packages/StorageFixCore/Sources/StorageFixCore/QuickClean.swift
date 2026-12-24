import Foundation

public enum MediaCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case screenshots, screenRecordings, largeVideos
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .screenshots: return "Old screenshots"
        case .screenRecordings: return "Screen recordings"
        case .largeVideos: return "Large videos"
        }
    }
}

public struct MediaItem: Equatable, Sendable, Identifiable {
    public var id: String
    public var isVideo: Bool
    public var isScreenshot: Bool
    public var isScreenRecording: Bool
    public var isFavorite: Bool
    public var created: Date?
    public var duration: TimeInterval
    public var pixelWidth: Int
    public var pixelHeight: Int
    /// Original resource size when known locally. Unknown stays nil.
    public var byteSize: Int64?

    public init(id: String, isVideo: Bool = false, isScreenshot: Bool = false, isScreenRecording: Bool = false,
                isFavorite: Bool = false, created: Date? = nil, duration: TimeInterval = 0,
                pixelWidth: Int = 0, pixelHeight: Int = 0, byteSize: Int64? = nil) {
        self.id = id
        self.isVideo = isVideo
        self.isScreenshot = isScreenshot
        self.isScreenRecording = isScreenRecording
        self.isFavorite = isFavorite
        self.created = created
        self.duration = duration
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.byteSize = byteSize
    }
}

public struct CleanupFilter: Equatable, Sendable {
    public var minimumScreenshotAgeDays: Int?
    public var largeVideoBytes: Int64

    public init(minimumScreenshotAgeDays: Int? = 30, largeVideoBytes: Int64 = 100_000_000) {
        self.minimumScreenshotAgeDays = minimumScreenshotAgeDays
        self.largeVideoBytes = largeVideoBytes
    }
}

public enum MediaClassifier {
    /// Each item belongs to at most one category, so nothing is double counted.
    public static func category(of item: MediaItem, filter: CleanupFilter, now: Date) -> MediaCategory? {
        if item.isVideo {
            if item.isScreenRecording { return .screenRecordings }
            if let size = item.byteSize { return size >= filter.largeVideoBytes ? .largeVideos : nil }
            return isLikelyLarge(item) ? .largeVideos : nil
        }
        guard item.isScreenshot else { return nil }
        if let days = filter.minimumScreenshotAgeDays {
            guard let created = item.created, now.timeIntervalSince(created) >= Double(days) * 86_400 else { return nil }
        }
        return .screenshots
    }

    /// Fallback for unknown sizes; the UI labels these "size unknown, approximate".
    public static func isLikelyLarge(_ item: MediaItem) -> Bool {
        item.duration >= 60 || (min(item.pixelWidth, item.pixelHeight) >= 2160 && item.duration >= 15)
    }

    public static func items(_ all: [MediaItem], in category: MediaCategory, filter: CleanupFilter, now: Date) -> [MediaItem] {
        all.filter { self.category(of: $0, filter: filter, now: now) == category }
            .sorted { ($0.created ?? .distantPast) > ($1.created ?? .distantPast) }
    }
}

/// Nothing is preselected and favorites are protected unless explicitly allowed.
public struct MediaSelection: Equatable, Sendable {
    public private(set) var ids: Set<String> = []
    public private(set) var includesFavorites = false

    public init() {}

    public func canSelect(_ item: MediaItem) -> Bool { includesFavorites || !item.isFavorite }

    public mutating func toggle(_ item: MediaItem) {
        if ids.contains(item.id) { ids.remove(item.id) } else if canSelect(item) { ids.insert(item.id) }
    }

    public mutating func selectAll(_ items: [MediaItem]) {
        ids.formUnion(items.filter(canSelect).map(\.id))
    }

    public mutating func clear() { ids = [] }

    public mutating func setIncludesFavorites(_ value: Bool, items: [MediaItem]) {
        includesFavorites = value
        if !value { ids.subtract(items.filter(\.isFavorite).map(\.id)) }
    }

    /// Drop ids that are no longer in the reviewed list.
    public mutating func reconcile(with items: [MediaItem]) {
        ids.formIntersection(items.map(\.id))
    }

    public func selected(from items: [MediaItem]) -> [MediaItem] { items.filter { ids.contains($0.id) } }

    public static func knownBytes(_ items: [MediaItem]) -> (bytes: Int64, unknownCount: Int) {
        (items.compactMap(\.byteSize).reduce(0, +), items.filter { $0.byteSize == nil }.count)
    }
}

public struct CleanupResult: Codable, Equatable, Sendable {
    public var approvedCount: Int
    public var deletedCount: Int
    public var before: StorageSnapshot?
    public var after: StorageSnapshot?
    public var date: Date

    /// Deleted count comes from reconciling the library, never from the request.
    public static func reconcile(approved: Set<String>, stillPresent: Set<String>, succeeded: Bool,
                                 before: StorageSnapshot?, after: StorageSnapshot?, date: Date) -> CleanupResult {
        let deleted = succeeded ? approved.subtracting(stillPresent).count : 0
        return CleanupResult(approvedCount: approved.count, deletedCount: deleted, before: before, after: after, date: date)
    }

    public var change: CapacityChange? { CapacityChange(before: before, after: after) }
}
