import StorageFixCore
import SwiftData
import SwiftUI

struct SystemDataView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @State private var updated = false
    @State private var full = false
    @State private var warning = false

    var body: some View {
        // Only a figure the user confirmed is ever shown.
        let figure = plans.first?.plan?.figures.first { $0.label.localizedCaseInsensitiveContains("System Data") }
        ActionScreen {
            HeroIllustration(symbol: "gearshape.2.fill")
            Headline(title: "System Data", message: "It varies. Growth alone doesn’t show a cause.")
            Card {
                Text(figure.map { "\(formatBytes($0.bytes)) · \($0.source.label)" } ?? "Size unknown")
                    .font(.title2.bold())
                Text("Storage Fix can’t inspect or remove system files.").font(.footnote)
            }
            Card {
                Toggle("Updated recently", isOn: $updated)
                Toggle("Critically full", isOn: $full)
                Toggle("Warning keeps showing", isOn: $warning)
            }
            Card(tint: Theme.teal.opacity(0.12)) {
                ForEach(SystemDataAdvisor.advice(recentlyUpdated: updated, criticallyFull: full,
                                                 persistentWarning: warning), id: \.self) {
                    Label($0, systemImage: "arrow.right.circle")
                }
            }
        } footer: {
            if let guide = model.library.guide("system-data") {
                NavigationLink("Start guide") { GuideView(guide: guide) }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationTitle("System Data")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WhatsAppView: View {
    @Environment(AppModel.self) private var model
    @State private var goal = WhatsAppGoal.freeSpace
    @State private var backedUp = YesNoUnsure.unsure
    @State private var missing = false
    @State private var inApp = ""
    @State private var iosFigure = ""

    var body: some View {
        let advice = WhatsAppAdvisor.advise(goal: goal, backedUp: backedUp, chatsMissing: missing)
        ActionScreen {
            HeroIllustration(symbol: "message.fill", color: Theme.green)
            Headline(title: "Is WhatsApp taking too much space?",
                     message: model.snapshot.map { "\(formatBytes($0.availableBytes)) available on iPhone · Device reading" }
                     ?? "iPhone space: not measured")
            Card {
                Picker("I want to", selection: $goal) {
                    ForEach(WhatsAppGoal.allCases) { Text($0.title).tag($0) }
                }
                Text("Important chats backed up?")
                Picker("Backed up", selection: $backedUp) {
                    ForEach(YesNoUnsure.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Chats are missing", isOn: $missing)
            }
            Card {
                Text("Optional figures").font(.headline)
                TextField("Shown in WhatsApp, e.g. 8 GB", text: $inApp).textFieldStyle(.roundedBorder)
                TextField("Shown in iPhone Storage, e.g. 9 GB", text: $iosFigure).textFieldStyle(.roundedBorder)
                if let bytes = ByteText.parse(inApp) { Text("WhatsApp: \(formatBytes(bytes)) · Entered by you") }
                if let bytes = ByteText.parse(iosFigure) { Text("iPhone Storage: \(formatBytes(bytes)) · Entered by you") }
            }
            if let caution = advice.caution {
                Card(tint: Color.orange.opacity(0.12)) { Label(caution, systemImage: "exclamationmark.triangle.fill") }
            }
            ForEach(advice.guideIDs, id: \.self) { GuideLink(id: $0) }
        } footer: {
            if let guide = advice.guideIDs.first.flatMap(model.library.guide) {
                NavigationLink("Start: \(guide.title)") { GuideView(guide: guide) }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationTitle("WhatsApp")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct BackupView: View {
    @Environment(\.modelContext) private var context
    @State private var sawTimestamp = YesNoUnsure.unsure
    @State private var answered = false
    @State private var error = ""
    @State private var quota = ""
    @State private var connection = YesNoUnsure.unsure

    var body: some View {
        ActionScreen {
            HeroIllustration(symbol: "icloud.fill", color: Theme.blue)
            Headline(title: "iCloud & Backup", message: "Never enter passwords or codes here.")
            ForEach(["icloud-full", "backup-now", "backup-failed", "backup-too-large", "icloud-photos", "whatsapp-backup"],
                    id: \.self) { GuideLink(id: $0) }
            Card {
                Text("If a backup failed").font(.headline)
                TextField("Exact error message", text: $error).textFieldStyle(.roundedBorder)
                TextField("Free iCloud space, e.g. 1 GB", text: $quota).textFieldStyle(.roundedBorder)
                Text("On stable Wi‑Fi?")
                Picker("Wi‑Fi", selection: $connection) {
                    ForEach(YesNoUnsure.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if connection != .yes { Text("Connect to stable Wi‑Fi and power first.").font(.footnote) }
                if let bytes = ByteText.parse(quota), bytes < 1_000_000_000 {
                    Text("Little iCloud space is left. Check “iCloud is full” first.").font(.footnote)
                }
                if !error.isEmpty {
                    Text("Keep this exact message for Apple Support if the backup fails again.").font(.footnote)
                }
            }
            Card {
                Text("Do you see a new successful backup time?").font(.headline)
                Picker("Backup time", selection: Binding(get: { sawTimestamp }, set: { sawTimestamp = $0; answered = true })) {
                    ForEach(YesNoUnsure.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                if answered {
                    Button("Save to history") {
                        let title = "iCloud: \(CompletionReport.backup(userSawTimestamp: sawTimestamp).title)"
                        context.insert(ActionRecord(title: title, state: .userMarkedDone, beforeBytes: nil))
                        answered = false
                    }
                    .frame(minHeight: 44)
                    Label(CompletionReport.backup(userSawTimestamp: sawTimestamp).title,
                          systemImage: sawTimestamp == .yes ? "checkmark.seal.fill" : "clock")
                        .font(.title3.bold())
                    Text("Based on your answer. iCloud results are separate from iPhone space.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
            }
        } footer: {
            EmptyView()
        }
        .navigationTitle("iCloud & Backup")
        .navigationBarTitleDisplayMode(.inline)
    }
}
