import StorageFixCore
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @AppStorage("unitStyle") private var unit = UnitStyle.decimal.rawValue
    @AppStorage("reminder") private var reminder = false
    @State private var reminderDenied = false
    @State private var confirmsReset = false

    var body: some View {
        Form {
            Section("Units and language") {
                Picker("Units", selection: $unit) {
                    Text("GB (like iPhone)").tag(UnitStyle.decimal.rawValue)
                    Text("GiB").tag(UnitStyle.binary.rawValue)
                }
                Text("Storage Fix is currently available in English.")
            }
            Section("Reminder") {
                Toggle("Weekly storage reminder", isOn: Binding(get: { reminder }, set: setReminder))
                if reminderDenied {
                    Text("Notifications are off for Storage Fix.")
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
            Section("Privacy") {
                Text("No account, no server, no third-party AI. Everything stays on your iPhone.")
                Text("Screenshots and their text are discarded after reading. Only values you confirm are kept.")
                Text("Photos access is used only for Quick Clean.")
            }
            Section("Help and about") {
                link("Apple: manage iPhone storage", "https://support.apple.com/en-us/108429")
                link("Apple: iCloud storage", "https://support.apple.com/en-us/108922")
                link("Apple Support", "https://support.apple.com/iphone")
                link("WhatsApp Help Center", "https://faq.whatsapp.com/")
                Text("Storage Fix by Oxmite Digital. Not affiliated with Apple or WhatsApp.")
            }
            Section {
                Button("Reset diagnosis and history", role: .destructive) { confirmsReset = true }
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Delete all plans and history on this iPhone?", isPresented: $confirmsReset,
                            titleVisibility: .visible) {
            Button("Reset", role: .destructive, action: reset)
        } message: {
            Text("Your photos are not affected.")
        }
    }

    @ViewBuilder private func link(_ title: String, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }

    private func setReminder(_ on: Bool) {
        reminderDenied = false
        guard on else {
            reminder = false
            Reminders.disable()
            return
        }
        Task {
            reminder = await Reminders.enable()
            reminderDenied = !reminder
        }
    }

    private func reset() {
        try? context.delete(model: PlanRecord.self)
        try? context.delete(model: SnapshotRecord.self)
        try? context.delete(model: ActionRecord.self)
        try? context.delete(model: CleanupRecord.self)
        DiagnosisDraft.clear()
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("step.") || key == "goalGB" {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
