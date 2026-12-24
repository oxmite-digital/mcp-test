import Foundation

public enum WhatsAppGoal: String, CaseIterable, Sendable, Identifiable {
    case freeSpace, shrinkBackup, preventGrowth, explainDifference
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .freeSpace: return "Free up iPhone space"
        case .shrinkBackup: return "Reduce backup storage"
        case .preventGrowth: return "Stop it growing"
        case .explainDifference: return "The numbers don’t match"
        }
    }
}

public enum YesNoUnsure: String, CaseIterable, Sendable {
    case yes, no, unsure
    public var title: String { self == .yes ? "Yes" : self == .no ? "No" : "Not sure" }
}

public struct WhatsAppAdvice: Equatable, Sendable {
    public var guideIDs: [String]
    public var caution: String?
}

public enum WhatsAppAdvisor {
    /// Missing chats stop all cleanup and backup-overwrite guidance.
    public static func advise(goal: WhatsAppGoal, backedUp: YesNoUnsure, chatsMissing: Bool) -> WhatsAppAdvice {
        if chatsMissing {
            return WhatsAppAdvice(guideIDs: ["whatsapp-missing"],
                                  caution: "Don’t delete anything or start a new backup. It could overwrite the copy you need.")
        }
        var ids: [String]
        switch goal {
        case .freeSpace: ids = ["whatsapp-free-up"]
        case .shrinkBackup: ids = ["whatsapp-backup"]
        case .preventGrowth: ids = ["whatsapp-prevent"]
        case .explainDifference: ids = ["whatsapp-discrepancy"]
        }
        guard backedUp != .yes, goal == .freeSpace || goal == .shrinkBackup else {
            return WhatsAppAdvice(guideIDs: ids, caution: nil)
        }
        ids.insert("whatsapp-backup", at: 0)
        if goal == .shrinkBackup { ids = ["whatsapp-backup"] }
        return WhatsAppAdvice(guideIDs: ids, caution: "Check your backup before deleting anything important.")
    }
}

public enum CompletionReport: String, Sendable {
    case confirmed, pending, unverified

    /// "Backup confirmed" only when the user reports a successful timestamp.
    public static func backup(userSawTimestamp: YesNoUnsure) -> CompletionReport {
        switch userSawTimestamp {
        case .yes: return .confirmed
        case .no: return .pending
        case .unsure: return .unverified
        }
    }

    public var title: String {
        switch self {
        case .confirmed: return "Backup confirmed"
        case .pending: return "Still pending"
        case .unverified: return "Unable to verify"
        }
    }
}

public enum SystemDataAdvisor {
    public static func advice(recentlyUpdated: Bool, criticallyFull: Bool, persistentWarning: Bool) -> [String] {
        var advice: [String] = []
        if recentlyUpdated {
            advice.append("After an update, iOS may keep working in the background. Restart and check again later.")
        }
        if criticallyFull {
            advice.append("Make a little room first: offload an unused app or remove downloads you can get again.")
        }
        advice.append("Restart your iPhone, then check storage again before anything more disruptive.")
        if persistentWarning {
            advice.append("If the warning stays after these steps, contact Apple Support.")
        }
        return advice
    }
}
