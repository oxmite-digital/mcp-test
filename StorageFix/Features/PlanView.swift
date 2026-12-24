import StorageFixCore
import SwiftData
import SwiftUI

struct PlanView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @State private var showsAll = false
    @State private var opened: PlanAction?

    var body: some View {
        let record = plans.first
        let plan = record?.plan
        ActionScreen {
            if let plan {
                Headline(title: plan.isFinished ? "Plan complete" : "Your fixing plan",
                         message: "\(plan.finishedCount) of \(plan.actions.count) handled")
                if plan.isFinished { CompletionBadge() }
                if !plan.figures.isEmpty {
                    Card {
                        Text("Your details").font(.headline)
                        ForEach(plan.figures) { figure in
                            Text("\(figure.scope.title) · \(figure.label): \(formatBytes(figure.bytes))")
                            Text(figure.source.label).font(.caption).foregroundStyle(Theme.muted)
                        }
                    }
                }
                ForEach(showsAll ? plan.actions : Array(plan.actions.prefix(RuleEngine.initialActionCount))) { action in
                    card(action, in: record)
                }
                if !showsAll && plan.actions.count > RuleEngine.initialActionCount {
                    Button("Show more") { withAnimation { showsAll = true } }.buttonStyle(SecondaryButtonStyle())
                }
                NavigationLink("Recheck storage") { RecheckView(baseline: plan.baseline) }
                    .frame(minHeight: 44)
            } else {
                HeroIllustration(symbol: "checklist")
                Headline(title: "No plan yet", message: "Run a diagnosis to get one.")
            }
        } footer: {
            if let next = plan?.nextAction {
                Button(next.isQuickClean ? "Open Quick Clean" : "Start guide: \(next.title)") { opened = next }
                    .buttonStyle(PrimaryButtonStyle())
            } else {
                Button("New diagnosis") { model.showsDiagnosis = true }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { action in
            if let id = action.guideID, let guide = model.library.guide(id) {
                GuideView(guide: guide, actionID: action.id)
            } else {
                QuickCleanView()
            }
        }
    }

    private func card(_ action: PlanAction, in record: PlanRecord?) -> some View {
        Card {
            Text(action.title).font(.title3.bold())
            Text(action.reason)
            Label(action.evidence, systemImage: "doc.text.magnifyingglass").font(.footnote).foregroundStyle(Theme.blue)
            Label(action.effort, systemImage: "clock").font(.footnote).foregroundStyle(Theme.muted)
            Label(action.safety, systemImage: "shield.fill").font(.footnote).foregroundStyle(Theme.amber)
            Text(action.state.title).font(.caption.bold())
            HStack {
                Button(action.isQuickClean ? "Quick Clean" : "Start guide") { opened = action }
                    .buttonStyle(SecondaryButtonStyle())
                if !action.state.isFinished {
                    Button("Skip") {
                        var plan = record?.plan
                        plan?.update(action.id, state: .skipped)
                        record?.plan = plan
                    }
                    .frame(minWidth: 60, minHeight: 44)
                }
            }
        }
    }
}

extension PlanAction: Hashable {
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
