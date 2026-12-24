import AVKit
import Photos
import StorageFixCore
import SwiftData
import SwiftUI

struct QuickCleanView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var library = PhotoLibrary()
    @State private var filter = CleanupFilter()

    var body: some View {
        ActionScreen {
            if library.hasAccess {
                categories
            } else {
                HeroIllustration(symbol: "photo.stack.fill", color: Theme.blue)
                if library.status == .notDetermined {
                    Headline(title: "Quick Clean",
                             message: "Optional. Photos access is needed to list your media. Nothing is uploaded or preselected.")
                } else {
                    Headline(title: "No Photos access",
                             message: "That’s fine. All guides still work. You can allow access in Settings.")
                }
            }
        } footer: {
            if library.status == .notDetermined {
                Button("Allow Photos access") { Task { await library.requestAccess() } }
                    .buttonStyle(PrimaryButtonStyle())
            } else if library.status == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationTitle("Quick Clean")
        .task { await library.reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await library.reload() } }
        }
    }

    @ViewBuilder private var categories: some View {
        if library.status == .limited {
            Card(tint: Color.orange.opacity(0.12)) {
                Text("Showing selected photos only")
                Button("Manage selection") { library.manageLimitedSelection() }.frame(minHeight: 44)
            }
        }
        if library.isLoading && library.items.isEmpty { ProgressView("Looking…") }
        ForEach(MediaCategory.allCases) { category in
            let count = MediaClassifier.items(library.items, in: category, filter: filter, now: .now).count
            NavigationLink {
                ReviewItemsView(category: category, library: library, filter: $filter)
            } label: {
                Card(tint: color(category).opacity(0.12)) {
                    Label(category.title, systemImage: symbol(category)).font(.title2.bold())
                        .foregroundStyle(color(category))
                    Text(category == .largeVideos ? "\(count) found · open to check sizes" : "\(count) items")
                }
            }
            .buttonStyle(.plain)
        }
        if !library.isLoading && library.items.isEmpty {
            Text("No screenshots or videos found.").foregroundStyle(Theme.muted)
        }
    }

    private func color(_ category: MediaCategory) -> Color {
        switch category {
        case .screenshots: return Theme.blue
        case .screenRecordings: return Theme.accent
        case .largeVideos: return Theme.amber
        }
    }

    private func symbol(_ category: MediaCategory) -> String {
        switch category {
        case .screenshots: return "camera.viewfinder"
        case .screenRecordings: return "record.circle"
        case .largeVideos: return "film.stack"
        }
    }
}

private struct ReviewItemsView: View {
    let category: MediaCategory
    let library: PhotoLibrary
    @Binding var filter: CleanupFilter

    @State private var selection = MediaSelection()
    @State private var previewed: MediaItem?
    @State private var reviewing = false

    private var items: [MediaItem] {
        MediaClassifier.items(library.items, in: category, filter: filter, now: .now)
    }

    var body: some View {
        let items = items
        ActionScreen {
            if category == .screenshots {
                Picker("Age", selection: $filter.minimumScreenshotAgeDays) {
                    Text("30+ days old").tag(Int?.some(30))
                    Text("All").tag(Int?.none)
                }
                .pickerStyle(.segmented)
            }
            if library.isMeasuring { ProgressView("Checking video sizes…") }
            if category == .largeVideos {
                Picker("Minimum size", selection: $filter.largeVideoBytes) {
                    Text("50 MB+").tag(Int64(50_000_000))
                    Text("100 MB+").tag(Int64(100_000_000))
                    Text("500 MB+").tag(Int64(500_000_000))
                }
                .pickerStyle(.segmented)
                Text("Items with unknown size are approximate, chosen by length or resolution.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            if items.contains(where: \.isFavorite) {
                Toggle("Allow selecting favorites", isOn: Binding(
                    get: { selection.includesFavorites },
                    set: { selection.setIncludesFavorites($0, items: items) }))
            }
            if items.isEmpty {
                HeroIllustration(symbol: "checkmark.circle", color: .gray)
                Headline(title: "Nothing here", message: "No items match this category.")
            } else {
                HStack {
                    Button("Select all") { selection.selectAll(items) }.frame(minHeight: 44)
                    Spacer()
                    Button("Clear") { selection.clear() }.frame(minHeight: 44)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 12) {
                    ForEach(items) { item in cell(item) }
                }
            }
        } footer: {
            Button(selection.ids.isEmpty ? "Review items" : "Review selected (\(selection.ids.count))") {
                reviewing = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selection.ids.isEmpty)
        }
        .navigationTitle(category.title)
        // Sizes are read only while a video category is on screen.
        .task(id: library.items.count) {
            guard category != .screenshots else { return }
            await library.measure(library.items.filter {
                $0.isVideo && $0.isScreenRecording == (category == .screenRecordings)
            }.map(\.id))
        }
        .onChange(of: library.items) { selection.reconcile(with: self.items) }
        .onChange(of: filter) { selection.reconcile(with: self.items) }
        .sheet(item: $previewed) { PreviewView(item: $0) }
        .navigationDestination(isPresented: $reviewing) {
            DeleteReviewView(library: library, items: selection.selected(from: items))
        }
    }

    private func cell(_ item: MediaItem) -> some View {
        let selected = selection.ids.contains(item.id)
        return VStack(spacing: 4) {
            Button { previewed = item } label: {
                Thumbnail(id: item.id)
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityLabel("Preview, \(describe(item))")
            Button { selection.toggle(item) } label: {
                Image(systemName: selected ? "checkmark.circle.fill" : item.isFavorite ? "heart.circle" : "circle")
                    .font(.title2)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .disabled(!selected && !selection.canSelect(item))
            .accessibilityLabel(selected ? "Deselect" : item.isFavorite ? "Select favorite" : "Select")
            if item.isVideo {
                Text(describe(item)).font(.caption2).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func describe(_ item: MediaItem) -> String {
        var parts: [String] = []
        if let date = item.created { parts.append(date.formatted(date: .abbreviated, time: .omitted)) }
        if item.isVideo {
            parts.append(Duration.seconds(item.duration).formatted(.time(pattern: .minuteSecond)))
            parts.append(item.byteSize.map(formatBytes) ?? "size unknown")
        }
        return parts.joined(separator: " · ")
    }
}

struct Thumbnail: View {
    let id: String
    @State private var image: UIImage?

    var body: some View {
        Color.gray.opacity(0.15)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .clipped()
            .onAppear {
                guard image == nil, let asset = PhotoLibrary.asset(id) else { return }
                let options = PHImageRequestOptions()
                options.isNetworkAccessAllowed = false
                options.deliveryMode = .opportunistic
                PHImageManager.default().requestImage(
                    for: asset, targetSize: CGSize(width: 300, height: 300), contentMode: .aspectFill,
                    options: options) { result, _ in
                        if let result { image = result }
                    }
            }
    }
}

private struct PreviewView: View {
    let item: MediaItem
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var unavailable = false

    var body: some View {
        NavigationStack {
            Group {
                if let player {
                    VideoPlayer(player: player)
                } else if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else if unavailable {
                    Text("Preview isn’t stored on this iPhone.").padding()
                } else {
                    ProgressView()
                }
            }
            .toolbar { Button("Close") { dismiss() } }
        }
        .onAppear(perform: load)
        .onDisappear { player?.pause() }
    }

    private func load() {
        guard let asset = PhotoLibrary.asset(item.id) else {
            unavailable = true
            return
        }
        if item.isVideo {
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = false
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { playerItem, _ in
                DispatchQueue.main.async {
                    if let playerItem { player = AVPlayer(playerItem: playerItem) } else { unavailable = true }
                }
            }
        } else {
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = false
            options.deliveryMode = .highQualityFormat
            PHImageManager.default().requestImage(
                for: asset, targetSize: CGSize(width: 1500, height: 1500), contentMode: .aspectFit,
                options: options) { result, _ in
                    if let result { image = result } else { unavailable = true }
                }
        }
    }
}

private struct DeleteReviewView: View {
    let library: PhotoLibrary
    @State var items: [MediaItem]

    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @State private var deleting = false
    @State private var result: CleanupResult?
    @State private var message: String?

    var body: some View {
        Group {
            if let result { outcome(result) } else { review }
        }
        .navigationTitle(result == nil ? "Review & delete" : "Result")
        .navigationBarBackButtonHidden(result != nil || deleting)
        // Sizes are checked only for what the user chose.
        .task {
            await library.measure(items.map(\.id))
            for index in items.indices {
                items[index].byteSize = library.items.first { $0.id == items[index].id }?.byteSize ?? items[index].byteSize
            }
        }
    }

    private var review: some View {
        let size = MediaSelection.knownBytes(items)
        return ActionScreen {
            Headline(title: "\(items.count) selected",
                     message: size.bytes > 0 ? "Known original size: \(formatBytes(size.bytes))" : "Size unknown")
            if size.unknownCount > 0 {
                Text("\(size.unknownCount) with unknown size. Space actually freed may differ.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            Card(tint: Color.orange.opacity(0.12)) {
                Label("With iCloud Photos on, deleting also removes these from your other devices.",
                      systemImage: "icloud")
                Label("Recently Deleted normally keeps them for up to 30 days, with some exceptions. Space may not free up right away.",
                      systemImage: "trash")
            }
            if let message { Card { Text(message) } }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
                ForEach(items) { item in
                    Thumbnail(id: item.id)
                        .frame(height: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        } footer: {
            Button("Delete selected (\(items.count))") { Task { await delete() } }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(deleting)
        }
    }

    private func outcome(_ result: CleanupResult) -> some View {
        ActionScreen {
            CompletionBadge(symbol: result.deletedCount > 0 ? "checkmark.seal.fill" : "info.circle.fill")
            Headline(title: "\(result.deletedCount) of \(result.approvedCount) deleted",
                     message: "Confirmed by checking your library.")
            Card {
                Text("Measured iPhone space").font(.headline)
                Text(result.change?.summary(unit: .preferred) ?? "Not measured").font(.title.bold())
                Text("Permanent removal happens in Photos > Recently Deleted. Do that only after saving what matters.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        } footer: {
            Button("Review another category") { dismiss() }.buttonStyle(PrimaryButtonStyle())
            NavigationLink("Recheck later") { RecheckView(baseline: result.before) }.frame(minHeight: 44)
            if plans.first != nil {
                NavigationLink("Back to plan") { PlanView() }.frame(minHeight: 44)
            }
        }
    }

    private func delete() async {
        deleting = true
        message = nil
        defer { deleting = false }
        let approved = Set(items.map(\.id))
        let before = model.refreshCapacity(context)
        switch await library.delete(approved) {
        case .cancelled:
            message = "Cancelled. Nothing was deleted."
        case .failed(let reason):
            message = "Nothing was confirmed deleted. \(reason)"
        case .finished(let deleted):
            let finished = CleanupResult.reconcile(approved: approved, stillPresent: approved.subtracting(deleted), succeeded: true,
                                                   before: before, after: model.refreshCapacity(context), date: .now)
            context.insert(CleanupRecord(finished))
            if finished.deletedCount > 0, let record = plans.first, var plan = record.plan {
                plan.update("quick-clean", state: .deletionConfirmed)
                record.plan = plan
            }
            result = finished
        }
    }
}
