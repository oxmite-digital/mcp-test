import Charts
import StorageFixCore
import SwiftData
import SwiftUI

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Query(sort: \SnapshotRecord.timestamp, order: .reverse) private var records: [SnapshotRecord]
    @Query(sort: \PlanRecord.createdAt, order: .reverse) private var plans: [PlanRecord]
    @Query(sort: \ActionRecord.date, order: .reverse) private var actions: [ActionRecord]
    @Query(sort: \CleanupRecord.date, order: .reverse) private var cleanups: [CleanupRecord]
    @AppStorage("goalGB") private var goalGB = 0
    @State private var days = 7

    var body: some View {
        let readings = records.compactMap(\.snapshot)
        ActionScreen {
            if let plan = plans.first?.plan, !plan.isFinished {
                Card(tint: Theme.teal.opacity(0.12)) {
                    Text("\(plan.actions.count - plan.finishedCount) actions remaining").font(.title2.bold())
                    NavigationLink("Resume plan") { PlanView() }.buttonStyle(SecondaryButtonStyle())
                }
            }
            Card {
                Text("Free-space goal").font(.headline)
                Stepper(goalGB == 0 ? "No goal" : "\(goalGB) GB", value: $goalGB, in: 0...500, step: 5)
                if goalGB > 0, let reading = model.snapshot {
                    let left = StorageProgress.goalRemaining(goalBytes: Int64(goalGB) * 1_000_000_000, reading: reading)
                    Text(left == 0 ? "Goal reached" : "\(formatBytes(left)) to go")
                }
            }
            Card {
                Text("Trend").font(.headline)
                Picker("Period", selection: $days) {
                    Text("Week").tag(7)
                    Text("Month").tag(30)
                }
                .pickerStyle(.segmented)
                if let trend = StorageProgress.trend(readings, days: days, now: .now) {
                    Text(trend.summary(unit: .preferred)).font(.title2.bold())
                    Chart(readings.filter { $0.timestamp > Date.now.addingTimeInterval(-Double(days) * 86_400) }) {
                        LineMark(x: .value("Date", $0.timestamp), y: .value("Available GB", Double($0.availableBytes) / 1e9))
                            .foregroundStyle(Theme.accent)
                    }
                    .frame(height: 160)
                } else {
                    Text("A trend appears after readings on two different days.").foregroundStyle(Theme.muted)
                }
            }
            if !actions.isEmpty {
                Card {
                    Text("Completed").font(.headline)
                    ForEach(actions.prefix(20)) { action in
                        Text("\(action.title) · \(action.state.title)")
                        Text(action.beforeBytes == nil ? "Reported by you" : verification(action.beforeBytes, action.afterBytes)).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            if !cleanups.isEmpty {
                Card {
                    Text("Quick Clean").font(.headline)
                    ForEach(cleanups.prefix(20)) { cleanup in
                        Text("\(cleanup.deletedCount) items deleted · \(cleanup.date.formatted(date: .abbreviated, time: .shortened))")
                        Text(verification(cleanup.beforeBytes, cleanup.afterBytes)).font(.caption).foregroundStyle(Theme.muted)
                    }
                }
            }
            Card {
                Text("Readings").font(.headline)
                if readings.isEmpty { Text("No valid readings yet.") }
                ForEach(readings.prefix(30)) { reading in
                    Text("\(formatBytes(reading.availableBytes)) available")
                    Text("\(reading.timestamp.formatted(date: .abbreviated, time: .shortened)) · \(reading.source.label)")
                        .font(.caption).foregroundStyle(Theme.muted)
                }
            }
        } footer: {
            Button("Check storage now") { model.refreshCapacity(context) }.buttonStyle(PrimaryButtonStyle())
        }
        .navigationTitle("Progress")
    }

    private func verification(_ before: Int64?, _ after: Int64?) -> String {
        guard let before, let after else { return "Change not measured" }
        let delta = after - before
        if delta == 0 { return "Measured: no change" }
        return "Measured: \(formatBytes(abs(delta))) \(delta > 0 ? "more" : "less") available"
    }
}
