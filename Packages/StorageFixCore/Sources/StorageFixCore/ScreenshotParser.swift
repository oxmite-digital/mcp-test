import Foundation

public enum FigureScope: String, Codable, CaseIterable, Sendable {
    case device, iCloud, whatsApp

    public var title: String {
        switch self {
        case .device: return "iPhone"
        case .iCloud: return "iCloud"
        case .whatsApp: return "WhatsApp"
        }
    }
}

/// A figure the user can edit and must confirm before it is used.
public struct StorageFigure: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public var scope: FigureScope
    public var label: String
    public var bytes: Int64
    public var source: FigureSource

    public init(id: UUID = UUID(), scope: FigureScope, label: String, bytes: Int64, source: FigureSource) {
        self.id = id
        self.scope = scope
        self.label = label
        self.bytes = bytes
        self.source = source
    }

    /// Applying a user edit overrides the recognized value and its source.
    public func edited(label: String, bytes: Int64) -> StorageFigure {
        guard label != self.label || bytes != self.bytes else { return self }
        return StorageFigure(id: id, scope: scope, label: label, bytes: bytes, source: .userEntry)
    }
}

public struct RecognizedLine: Equatable, Sendable {
    public let text: String
    public let confidence: Double

    public init(_ text: String, confidence: Double = 1) {
        self.text = text
        self.confidence = confidence
    }
}

public enum ParseFlag: String, Sendable, CaseIterable {
    case unrelated, lowConfidence, missingUnit, ambiguousLabel, conflictingTotals, outOfRange

    public var message: String {
        switch self {
        case .unrelated: return "This doesn’t look like a storage screen. Retake it or enter details manually."
        case .lowConfidence: return "The text was hard to read. Check every value, or retake the screenshot."
        case .missingUnit: return "Some numbers had no unit and were left out."
        case .ambiguousLabel: return "Some amounts had no clear name. Rename or remove them."
        case .conflictingTotals: return "The totals don’t agree. Please correct them."
        case .outOfRange: return "Some values are larger than expected. Please check them."
        }
    }
}

public struct ParsedScreenshot: Equatable, Sendable {
    public var scope: FigureScope
    public var figures: [StorageFigure]
    public var flags: Set<ParseFlag>
}

public enum ScreenshotParser {
    public static let usedLabel = "Used"
    public static let totalLabel = "Total"
    public static let unknownLabel = "Unlabelled"

    private static let categories = [
        "System Data", "iOS", "Applications", "Apps", "Photos", "Videos", "Messages", "Media", "Mail",
        "WhatsApp", "Music", "Podcasts", "Safari", "Backups", "Documents", "Instagram", "Facebook",
        "TikTok", "Telegram", "YouTube", "Netflix", "Spotify", "Other",
    ]

    /// Lines must be in reading order (top to bottom).
    public static func parse(_ lines: [RecognizedLine]) -> ParsedScreenshot {
        let all = lines.map(\.text).joined(separator: "\n").lowercased()
        let scope: FigureScope
        if all.contains("icloud") && !all.contains("iphone storage") {
            scope = .iCloud
        } else if all.contains("manage storage") && (all.contains("whatsapp") || all.contains("forwarded") || all.contains("chats")) {
            scope = .whatsApp
        } else {
            scope = .device
        }

        var figures: [StorageFigure] = []
        var flags = Set<ParseFlag>()
        var totals: [Int64] = []
        var pendingLabel: String?

        func add(_ label: String, _ bytes: Int64) {
            figures.append(StorageFigure(scope: scope, label: label, bytes: bytes, source: .screenshot))
        }

        for line in lines {
            let text = line.text.trimmingCharacters(in: .whitespaces)
            let amounts = ByteText.amounts(in: text)
            let known = categories.first { containsWord($0, in: text) }

            if amounts.isEmpty {
                if text.range(of: #"^\d+([.,]\d+)?$"#, options: .regularExpression) != nil {
                    flags.insert(.missingUnit)
                }
                if let known { pendingLabel = known == "WhatsApp" ? known : text }
                continue
            }
            if line.confidence < 0.5 { flags.insert(.lowConfidence) }

            if amounts.count >= 2, text.lowercased().contains(" of ") {
                add(usedLabel, amounts[0].bytes)
                add(totalLabel, amounts[1].bytes)
                totals.append(amounts[1].bytes)
                if amounts[0].bytes > amounts[1].bytes { flags.insert(.conflictingTotals) }
            } else {
                var prefix = String(text[text.startIndex..<amounts[0].range.lowerBound])
                prefix = prefix.trimmingCharacters(in: CharacterSet(charactersIn: " :-•·"))
                if let known {
                    add(known == "Apps" ? "Apps" : known, amounts[0].bytes)
                } else if prefix.rangeOfCharacter(from: .letters) != nil {
                    add(prefix, amounts[0].bytes)
                } else if let pendingLabel {
                    add(pendingLabel, amounts[0].bytes)
                } else {
                    add(unknownLabel, amounts[0].bytes)
                    flags.insert(.ambiguousLabel)
                }
            }
            pendingLabel = nil
        }

        if Set(totals).count > 1 { flags.insert(.conflictingTotals) }
        if let total = totals.first,
           figures.contains(where: { $0.label != totalLabel && $0.bytes > total }) {
            flags.insert(.outOfRange)
        }
        if figures.contains(where: { $0.bytes > 8_000_000_000_000 }) { flags.insert(.outOfRange) }

        let looksRelated = all.contains("storage") || all.contains("icloud") || all.contains("system data")
        if figures.isEmpty || !looksRelated {
            flags.insert(.unrelated)
            figures = []
        }
        return ParsedScreenshot(scope: scope, figures: figures, flags: flags)
    }

    private static func containsWord(_ word: String, in text: String) -> Bool {
        let pattern = "(?<![A-Za-z])\(NSRegularExpression.escapedPattern(for: word))(?![A-Za-z])"
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
