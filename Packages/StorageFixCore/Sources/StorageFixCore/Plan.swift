import Foundation

public enum Concern: String, Codable, CaseIterable, Sendable, Identifiable {
    case deviceFull, systemData, whatsApp, iCloudFull, backupFailed, notSure
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .deviceFull: return "My iPhone is full"
        case .systemData: return "System Data is huge"
        case .whatsApp: return "WhatsApp is too large"
        case .iCloudFull: return "iCloud is full"
        case .backupFailed: return "Backup failed"
        case .notSure: return "I’m not sure"
        }
    }
}

public struct DiagnosisInput: Equatable, Sendable {
    public var concerns: Set<Concern>
    public var figures: [StorageFigure]
    public var snapshot: StorageSnapshot?

    public init(concerns: Set<Concern> = [], figures: [StorageFigure] = [], snapshot: StorageSnapshot? = nil) {
        self.concerns = concerns
        self.figures = figures
        self.snapshot = snapshot
    }
}

public enum ActionState: String, Codable, Sendable, CaseIterable {
    case notStarted, inProgress, userMarkedDone, skipped, needsHelp, deletionConfirmed

    public var title: String {
        switch self {
        case .notStarted: return "Not started"
        case .inProgress: return "In progress"
        case .userMarkedDone: return "Marked done"
        case .skipped: return "Skipped"
        case .needsHelp: return "Needs help"
        case .deletionConfirmed: return "Deletion confirmed"
        }
    }

    public var isFinished: Bool { self == .userMarkedDone || self == .skipped || self == .deletionConfirmed }
}

public struct PlanAction: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var reason: String
    public var evidence: String
    public var effort: String
    public var safety: String
    /// Guide to open, or nil for Quick Clean.
    public var guideID: String?
    public var state: ActionState
    public var stepIndex: Int

    public var isQuickClean: Bool { guideID == nil }
}

public struct FixPlan: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var createdAt: Date
    public var concerns: [Concern]
    public var figures: [StorageFigure]
    public var baseline: StorageSnapshot?
    public var actions: [PlanAction]

    public var isFinished: Bool { actions.allSatisfy { $0.state.isFinished } }
    public var finishedCount: Int { actions.filter { $0.state.isFinished }.count }
    /// Resume an in-progress action first, otherwise the next open one.
    public var nextAction: PlanAction? {
        actions.first { $0.state == .inProgress } ?? actions.first { !$0.state.isFinished }
    }

    public mutating func update(_ actionID: String, state: ActionState, stepIndex: Int? = nil) {
        guard let index = actions.firstIndex(where: { $0.id == actionID }) else { return }
        actions[index].state = state
        if let stepIndex { actions[index].stepIndex = stepIndex }
    }
}
