import StorageFixCore
import SwiftData
import SwiftUI

struct RecheckView: View {
    let baseline: StorageSnapshot?

    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ActionRecord.date, order: .reverse) private var actions: [ActionRecord]
    @State private var after: StorageSnapshot?
    @State private var measured = false
    @State private var whatsApp = ""
    @State private var iCloud = ""

    var body: some View {
        let change = CapacityChange(before: baseline, after: after)
        ActionScreen {
            Headline(title: "Storage check", message: "Same measurement, before and now.")
            Card {
                row("Before", baseline)
                row("Now", after)
            }
            Card(tint: Theme.teal.opacity(0.12)) {
                Text(measured ? (change?.summary(unit: .preferred) ?? "Not measured") : "Not measured")
                    .font(.largeTitle.bold())
                Text("Other activity on your iPhone also changes this, so the cause can’t be guaranteed.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            Card {
                Text("Optional: updated figures").font(.headline)
                TextField("WhatsApp storage, e.g. 3 GB", text: $whatsApp).textFieldStyle(.roundedBorder)
                TextField("iCloud used, e.g. 4 GB", text: $iCloud).textFieldStyle(.roundedBorder)
                ForEach(entered, id: \.0) { name, bytes in
                    Text("\(name): \(formatBytes(bytes)) · \(FigureSource.userEntry.label)")
                }
                Text("Kept separate. Never added to the iPhone change.").font(.footnote).foregroundStyle(Theme.muted)
            }
        } footer: {
            Button(measured ? "Measure again" : "Measure now", action: measure).buttonStyle(PrimaryButtonStyle())
            Button("Back") { dismiss() }.frame(minHeight: 44)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var entered: [(String, Int64)] {
        [("WhatsApp", whatsApp), ("iCloud", iCloud)].compactMap { name, text in
            ByteText.parse(text).map { (name, $0) }
        }
    }

    private func row(_ title: String, _ snapshot: StorageSnapshot?) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.headline)
            if let snapshot {
                Text("\(formatBytes(snapshot.availableBytes)) available")
                Text("\(snapshot.source.label), \(snapshot.timestamp.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(Theme.muted)
            } else {
                Text("Not measured")
            }
        }
    }

    private func measure() {
        after = model.refreshCapacity(context)
        measured = true
        if let after, let latest = actions.first(where: { $0.beforeBytes != nil && $0.afterBytes == nil }) {
            latest.afterBytes = after.availableBytes
        }
    }
}
