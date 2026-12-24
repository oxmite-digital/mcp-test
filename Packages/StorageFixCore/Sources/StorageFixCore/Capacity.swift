import Foundation

/// Where a figure shown to the user came from.
public enum FigureSource: String, Codable, Sendable {
    case deviceReading, screenshot, userEntry

    public var label: String {
        switch self {
        case .deviceReading: return "Device reading"
        case .screenshot: return "From your screenshot"
        case .userEntry: return "Entered by you"
        }
    }
}

/// One valid capacity measurement. Invalid readings cannot be constructed.
public struct StorageSnapshot: Codable, Equatable, Sendable, Identifiable {
    public static let importantUsageMetric = "availableForImportantUsage"

    public let id: UUID
    public let timestamp: Date
    public let totalBytes: Int64
    public let availableBytes: Int64
    public let source: FigureSource
    public let metric: String

    public init?(id: UUID = UUID(), timestamp: Date, totalBytes: Int64?, availableBytes: Int64?,
                 source: FigureSource = .deviceReading, metric: String = StorageSnapshot.importantUsageMetric) {
        guard let total = totalBytes, let available = availableBytes,
              total > 0, available >= 0, available <= total else { return nil }
        self.id = id
        self.timestamp = timestamp
        self.totalBytes = total
        self.availableBytes = available
        self.source = source
        self.metric = metric
    }

    public var usedBytes: Int64 { totalBytes - availableBytes }
    public var usedFraction: Double { Double(usedBytes) / Double(totalBytes) }
    /// Calm "low space" hint: under 10% or under 5 GB free.
    public var isLowSpace: Bool { availableBytes < 5_000_000_000 || usedFraction > 0.9 }
}

/// Signed change in available space between two readings of the same metric.
public struct CapacityChange: Equatable, Sendable {
    public let before: StorageSnapshot
    public let after: StorageSnapshot

    public init?(before: StorageSnapshot?, after: StorageSnapshot?) {
        guard let before, let after, before.metric == after.metric,
              after.timestamp >= before.timestamp else { return nil }
        self.before = before
        self.after = after
    }

    public var deltaBytes: Int64 { after.availableBytes - before.availableBytes }

    public func summary(unit: UnitStyle = .decimal) -> String {
        if deltaBytes == 0 { return "No change in available space" }
        let amount = ByteText.format(abs(deltaBytes), unit: unit)
        return deltaBytes > 0 ? "\(amount) more available" : "\(amount) less available"
    }
}
