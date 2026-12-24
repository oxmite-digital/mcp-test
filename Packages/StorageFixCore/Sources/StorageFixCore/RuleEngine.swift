import Foundation

public struct Rule: Codable, Sendable {
    public struct Trigger: Codable, Sendable {
        public var concerns: [Concern]?
        public var figureLabel: String?
        public var figureScope: FigureScope?
        public var minBytes: Int64?
        public var lowSpace: Bool?
        public var always: Bool?
    }

    public var id: String
    public var title: String
    public var reason: String
    public var effort: String
    public var safety: String
    public var guideID: String?
    public var urgency: Int
    public var relevance: Int
    public var risk: Int
    public var effortScore: Int
    public var triggers: [Trigger]
}

public struct RuleSet: Codable, Sendable {
    public var version: Int
    public var rules: [Rule]

    public static let empty = RuleSet(version: 0, rules: [])

    public static func bundled() throws -> RuleSet { try Resource.load("rules") }
}

enum Resource {
    static func load<T: Decodable>(_ name: String) throws -> T {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }
}

/// Deterministic ranking. Never estimates reclaimable space.
public struct RuleEngine: Sendable {
    public static let initialActionCount = 3
    public let ruleSet: RuleSet

    public init(ruleSet: RuleSet) { self.ruleSet = ruleSet }

    public func plan(for input: DiagnosisInput, now: Date) -> FixPlan {
        var scored: [(score: Int, order: Int, action: PlanAction)] = []
        for (order, rule) in ruleSet.rules.enumerated() {
            let matches = rule.triggers.compactMap { match($0, input) }
            guard let best = matches.max(by: { $0.confidence < $1.confidence }) else { continue }
            let score = rule.urgency * 4 + rule.relevance * 3 + best.confidence * 3 - rule.risk * 2 - rule.effortScore
            let action = PlanAction(id: rule.id, title: rule.title, reason: rule.reason, evidence: best.evidence,
                                    effort: rule.effort, safety: rule.safety, guideID: rule.guideID,
                                    state: .notStarted, stepIndex: 0)
            scored.append((score, order, action))
        }
        let actions = scored.sorted { $0.score != $1.score ? $0.score > $1.score : $0.order < $1.order }.map(\.action)
        return FixPlan(id: UUID(), createdAt: now, concerns: input.concerns.sorted { $0.rawValue < $1.rawValue },
                       figures: input.figures, baseline: input.snapshot, actions: actions)
    }

    private func match(_ trigger: Rule.Trigger, _ input: DiagnosisInput) -> (confidence: Int, evidence: String)? {
        if let concerns = trigger.concerns {
            guard let hit = concerns.first(where: { input.concerns.contains($0) }) else { return nil }
            return (3, "You told us: \(hit.title)")
        }
        if let label = trigger.figureLabel {
            guard let figure = input.figures.first(where: {
                $0.label.localizedCaseInsensitiveContains(label)
                    && (trigger.figureScope == nil || $0.scope == trigger.figureScope)
                    && $0.bytes >= (trigger.minBytes ?? 0)
            }) else { return nil }
            return (2, "\(figure.source.label): \(figure.label) \(ByteText.format(figure.bytes))")
        }
        if trigger.lowSpace == true {
            guard let snapshot = input.snapshot, snapshot.isLowSpace else { return nil }
            return (2, "Device reading: \(ByteText.format(snapshot.availableBytes)) available")
        }
        if trigger.always == true {
            return (0, "General storage guidance")
        }
        return nil
    }
}
