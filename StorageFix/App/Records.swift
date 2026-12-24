import Foundation
import StorageFixCore
import SwiftData

@Model final class SnapshotRecord {
    var timestamp: Date
    var totalBytes: Int64
    var availableBytes: Int64
    var sourceRaw: String
    var metric: String

    init(_ snapshot: StorageSnapshot) {
        timestamp = snapshot.timestamp
        totalBytes = snapshot.totalBytes
        availableBytes = snapshot.availableBytes
        sourceRaw = snapshot.source.rawValue
        metric = snapshot.metric
    }

    var snapshot: StorageSnapshot? {
        StorageSnapshot(timestamp: timestamp, totalBytes: totalBytes, availableBytes: availableBytes,
                        source: FigureSource(rawValue: sourceRaw) ?? .deviceReading, metric: metric)
    }
}

@Model final class PlanRecord {
    var createdAt: Date
    var payload: Data

    init(_ plan: FixPlan) {
        createdAt = plan.createdAt
        payload = (try? JSONEncoder().encode(plan)) ?? Data()
    }

    var plan: FixPlan? {
        get { try? JSONDecoder().decode(FixPlan.self, from: payload) }
        set { if let newValue, let data = try? JSONEncoder().encode(newValue) { payload = data } }
    }
}

@Model final class CleanupRecord {
    var date: Date
    var approvedCount: Int
    var deletedCount: Int
    var beforeBytes: Int64?
    var afterBytes: Int64?

    init(_ result: CleanupResult) {
        date = result.date
        approvedCount = result.approvedCount
        deletedCount = result.deletedCount
        beforeBytes = result.before?.availableBytes
        afterBytes = result.after?.availableBytes
    }
}

/// Completion (what the user says) is stored apart from verification (what was measured).
@Model final class ActionRecord {
    var date: Date
    var title: String
    var stateRaw: String
    var beforeBytes: Int64?
    var afterBytes: Int64?

    init(title: String, state: ActionState, beforeBytes: Int64?, date: Date = .now) {
        self.title = title
        self.stateRaw = state.rawValue
        self.beforeBytes = beforeBytes
        self.date = date
    }

    var state: ActionState { ActionState(rawValue: stateRaw) ?? .userMarkedDone }
}
