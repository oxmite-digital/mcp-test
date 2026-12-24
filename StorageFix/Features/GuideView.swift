import StorageFixCore
import SwiftData
import SwiftUI

struct GuideView: View {
    let guide: Guide
    var actionID: String?

    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @State private var index = 0
    @State private var showsHelp = false
    @State private var done = false

    private var stepKey: String { "step.\(guide.id)" }
    private var isLast: Bool { index >= guide.steps.count - 1 }

    var body: some View {
        Group {
            if done { completion } else { steps }
        }
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: resume)
        .sheet(isPresented: $showsHelp) { help }
    }

    private var steps: some View {
        let step = guide.steps[min(index, guide.steps.count - 1)]
        return ActionScreen {
            ProgressView(value: Double(index + 1), total: Double(guide.steps.count)) {
                Text("Step \(index + 1) of \(guide.steps.count)").font(.footnote)
            }
            if let warning = guide.warning {
                Card(tint: Color.orange.opacity(0.12)) {
                    Label(warning, systemImage: "exclamationmark.triangle.fill").font(.subheadline)
                }
            }
            HeroIllustration(symbol: step.symbol).id(index)
            Headline(title: step.title, message: step.instruction)
            PathIllustration(path: step.path)
        } footer: {
            if isLast {
                Button("Done") { finish(.userMarkedDone) }.buttonStyle(PrimaryButtonStyle())
                Button("Not now") { finish(.skipped) }.frame(minHeight: 44)
            } else {
                Button("Next") { move(1) }.buttonStyle(PrimaryButtonStyle())
            }
            ViewThatFits(in: .horizontal) {
                HStack {
                    backButton
                    Spacer()
                    helpButton
                }
                VStack {
                    helpButton
                    backButton
                }
            }
        }
    }

    private var backButton: some View {
        Button("Back") { move(-1) }.disabled(index == 0).frame(minWidth: 60, minHeight: 44)
    }

    private var helpButton: some View {
        Button("I can’t find this setting") { showsHelp = true }.frame(minHeight: 44)
    }

    private var completion: some View {
        ActionScreen {
            CompletionBadge()
            Headline(title: "Marked done",
                     message: "\(guide.title). Recheck to see what your iPhone measures now.")
        } footer: {
            NavigationLink("Recheck storage") { RecheckView(baseline: plans.first?.plan?.baseline ?? model.snapshot) }
                .buttonStyle(PrimaryButtonStyle())
            Button(actionID == nil ? "Back" : "Back to plan") { dismiss() }.frame(minHeight: 44)
        }
    }

    private var help: some View {
        ActionScreen {
            Headline(title: "Can’t find it?", message: guide.fallback)
            Card {
                Text("Written for: \(guide.appVersions)")
                Text("Written \(guide.reviewed). Menus can differ on your version.")
                if let url = URL(string: guide.sourceURL) { Link("Official help", destination: url) }
            }
        } footer: {
            Button("Back to step") { showsHelp = false }.buttonStyle(PrimaryButtonStyle())
            if actionID != nil {
                Button("Mark as needs help") {
                    update(.needsHelp)
                    showsHelp = false
                    dismiss()
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func resume() {
        let action = plans.first?.plan?.actions.first { $0.id == actionID }
        let saved = action?.stepIndex ?? UserDefaults.standard.integer(forKey: stepKey)
        index = max(0, min(saved, guide.steps.count - 1))
        if let action, !action.state.isFinished { update(.inProgress) }
    }

    private func move(_ delta: Int) {
        withAnimation { index = max(0, min(index + delta, guide.steps.count - 1)) }
        UserDefaults.standard.set(index, forKey: stepKey)
        let state = plans.first?.plan?.actions.first { $0.id == actionID }?.state
        if let state, !state.isFinished { update(.inProgress) }
    }

    private func update(_ state: ActionState) {
        guard let actionID, let record = plans.first, var plan = record.plan else { return }
        plan.update(actionID, state: state, stepIndex: index)
        record.plan = plan
    }

    private func finish(_ state: ActionState) {
        update(state)
        UserDefaults.standard.removeObject(forKey: stepKey)
        if state == .userMarkedDone {
            let reading = model.refreshCapacity(context)
            context.insert(ActionRecord(title: guide.title, state: state, beforeBytes: reading?.availableBytes))
            withAnimation { done = true }
        } else {
            dismiss()
        }
    }
}

/// Labelled menu path. It is a picture of where to go, not a control.
struct PathIllustration: View {
    let path: [String]

    var body: some View {
        VStack(spacing: 6) {
            Text("Where to look (illustration)").font(.caption).foregroundStyle(Theme.muted)
            ForEach(Array(path.enumerated()), id: \.offset) { offset, name in
                if offset > 0 { Image(systemName: "chevron.down").foregroundStyle(Theme.muted) }
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Theme.blue.opacity(0.1), in: Capsule())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Path: " + path.joined(separator: ", then "))
    }
}
