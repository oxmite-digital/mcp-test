import PhotosUI
import StorageFixCore
import SwiftData
import SwiftUI

/// Saved so switching to Settings, or a restart, doesn't lose the answers.
struct DiagnosisDraft: Codable {
    var concerns: Set<Concern> = []
    var figures: [StorageFigure] = []

    static func load() -> DiagnosisDraft {
        UserDefaults.standard.data(forKey: "diagnosisDraft")
            .flatMap { try? JSONDecoder().decode(DiagnosisDraft.self, from: $0) } ?? DiagnosisDraft()
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: "diagnosisDraft")
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: "diagnosisDraft") }
}

private enum DiagnosisStep: Hashable { case input, review, plan }

struct DiagnosisFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var path: [DiagnosisStep] = []
    @State private var draft = DiagnosisDraft.load()
    @State private var flags: Set<ParseFlag> = []
    @State private var captureDate: Date?

    var body: some View {
        NavigationStack(path: $path) {
            concerns
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
                .navigationDestination(for: DiagnosisStep.self) { step in
                    switch step {
                    case .input:
                        ScreenshotInputView(draft: $draft, flags: $flags, captureDate: $captureDate,
                                            review: { path.append(.review) }, skip: buildPlan)
                    case .review:
                        ReviewView(draft: $draft, flags: flags, captureDate: captureDate, confirm: buildPlan)
                    case .plan:
                        PlanView()
                            .navigationBarBackButtonHidden()
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
                    }
                }
        }
        .onChange(of: draft.concerns) { draft.save() }
        .onChange(of: draft.figures) { draft.save() }
    }

    private var concerns: some View {
        ActionScreen {
            Headline(title: "What’s wrong?", message: "Pick all that apply.")
            ForEach(Concern.allCases) { concern in
                let selected = draft.concerns.contains(concern)
                Button {
                    withAnimation(.spring) {
                        if selected { draft.concerns.remove(concern) } else { draft.concerns.insert(concern) }
                    }
                } label: {
                    ChoiceRow(title: concern.title, symbol: symbol(concern),
                              trailing: selected ? "checkmark.circle.fill" : "circle")
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        } footer: {
            Button("Next") { path.append(.input) }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(draft.concerns.isEmpty)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func symbol(_ concern: Concern) -> String {
        switch concern {
        case .deviceFull: return "iphone"
        case .systemData: return "gearshape.2.fill"
        case .whatsApp: return "message.fill"
        case .iCloudFull: return "icloud.fill"
        case .backupFailed: return "exclamationmark.icloud.fill"
        case .notSure: return "questionmark.circle.fill"
        }
    }

    private func buildPlan() {
        let input = DiagnosisInput(concerns: draft.concerns, figures: draft.figures,
                                   snapshot: model.refreshCapacity(context))
        context.insert(PlanRecord(model.engine.plan(for: input, now: .now)))
        try? context.save()
        DiagnosisDraft.clear()
        path.append(.plan)
    }
}

private struct ScreenshotInputView: View {
    @Binding var draft: DiagnosisDraft
    @Binding var flags: Set<ParseFlag>
    @Binding var captureDate: Date?
    let review: () -> Void
    let skip: () -> Void

    @State private var picked: PhotosPickerItem?
    @State private var reading = false
    @State private var message: String?

    var body: some View {
        ActionScreen {
            HeroIllustration(symbol: "text.viewfinder", color: Theme.blue)
            Headline(title: "Add more detail", message: "Optional. Text is read on your iPhone.")
            Card {
                Text("Take a screenshot of one of these").font(.headline)
                Label("Settings > General > iPhone Storage", systemImage: "iphone")
                Label("Settings > your name > iCloud", systemImage: "icloud")
                Label("WhatsApp > Settings > Storage and data > Manage storage", systemImage: "message")
            }
            if reading { ProgressView("Reading screenshot…") }
            if let message {
                Card(tint: Color.orange.opacity(0.12)) { Text(message) }
            }
            PhotosPicker(selection: $picked, matching: .images) {
                Label("Add storage screenshot", systemImage: "photo.badge.plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            Button("Enter details manually", action: review).buttonStyle(SecondaryButtonStyle())
        } footer: {
            if draft.figures.isEmpty {
                Button("Skip and see my plan", action: skip).buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Review \(draft.figures.count) values", action: review).buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { await read(item) }
        }
    }

    private func read(_ item: PhotosPickerItem) async {
        reading = true
        message = nil
        defer {
            reading = false
            picked = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                message = "That picture couldn’t be opened. Try another or enter details manually."
                return
            }
            let parsed = try await ScreenshotReader.read(data)
            flags.formUnion(parsed.flags)
            guard !parsed.figures.isEmpty else {
                message = ParseFlag.unrelated.message
                return
            }
            captureDate = ScreenshotReader.captureDate(data)
            // A new screenshot of the same kind replaces the older one; kinds are never summed.
            draft.figures.removeAll { $0.scope == parsed.scope && $0.source == .screenshot }
            draft.figures += parsed.figures
            review()
        } catch {
            message = "The text couldn’t be read. Retake the screenshot or enter details manually."
        }
    }
}

private struct FigureRow: Identifiable {
    let id = UUID()
    var original: StorageFigure?
    var scope: FigureScope
    var label: String
    var amount: String

    var figure: StorageFigure? {
        let name = label.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return nil }
        // An untouched value keeps its exact bytes and source.
        if let original, amount == formatBytes(original.bytes), scope == original.scope {
            return original.edited(label: name, bytes: original.bytes)
        }
        guard let bytes = ByteText.parse(amount) else { return nil }
        return StorageFigure(scope: scope, label: name, bytes: bytes, source: .userEntry)
    }
}

private struct ReviewView: View {
    @Binding var draft: DiagnosisDraft
    let flags: Set<ParseFlag>
    let captureDate: Date?
    let confirm: () -> Void

    @State private var rows: [FigureRow] = []
    @State private var isCurrent = false

    private var fromScreenshot: Bool { rows.contains { $0.original?.source == .screenshot } }
    private var valid: Bool { rows.allSatisfy { $0.figure != nil } && (!fromScreenshot || isCurrent) }

    var body: some View {
        ActionScreen {
            Headline(title: "Check details", message: "Your edits replace what was read.")
            ForEach(ParseFlag.allCases.filter(flags.contains), id: \.self) { flag in
                Card(tint: Color.orange.opacity(0.12)) {
                    Label(flag.message, systemImage: "exclamationmark.circle")
                }
            }
            ForEach($rows) { $row in
                Card {
                    Text(row.original?.source.label ?? FigureSource.userEntry.label)
                        .font(.caption.bold()).foregroundStyle(Theme.blue)
                    Picker("Where", selection: $row.scope) {
                        ForEach(FigureScope.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Name, e.g. WhatsApp", text: $row.label).textFieldStyle(.roundedBorder)
                    TextField("Amount with unit, e.g. 12 GB", text: $row.amount).textFieldStyle(.roundedBorder)
                    if row.figure == nil {
                        Text("Add a name and an amount with GB, MB or TB.").font(.footnote).foregroundStyle(Theme.amber)
                    }
                    Button("Remove", role: .destructive) { rows.removeAll { $0.id == row.id } }
                        .frame(minHeight: 44)
                }
            }
            Button {
                rows.append(FigureRow(original: nil, scope: .device, label: "", amount: ""))
            } label: {
                Label("Add a value", systemImage: "plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            if fromScreenshot {
                Toggle(isOn: $isCurrent) {
                    VStack(alignment: .leading) {
                        Text("These values are current")
                        Text(captureDate.map { "Screenshot taken \($0.formatted(date: .abbreviated, time: .shortened))" }
                             ?? "Screenshot time unknown")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            }
        } footer: {
            Button("Confirm and see plan") {
                draft.figures = rows.compactMap(\.figure)
                confirm()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!valid)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard rows.isEmpty else { return }
            rows = draft.figures.map {
                FigureRow(original: $0, scope: $0.scope, label: $0.label, amount: formatBytes($0.bytes))
            }
        }
    }
}
