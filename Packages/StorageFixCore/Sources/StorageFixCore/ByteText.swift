import Foundation

public enum UnitStyle: String, Codable, CaseIterable, Sendable {
    case decimal, binary
    var base: Double { self == .decimal ? 1000 : 1024 }
}

public enum ByteText {
    public static func format(_ bytes: Int64, unit: UnitStyle = .decimal) -> String {
        let suffixes = unit == .decimal ? ["B", "KB", "MB", "GB", "TB"] : ["B", "KiB", "MiB", "GiB", "TiB"]
        var value = Double(bytes)
        var index = 0
        while abs(value) >= unit.base && index < suffixes.count - 1 {
            value /= unit.base
            index += 1
        }
        var text = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
        if text.hasSuffix(".0") { text.removeLast(2) }
        return "\(text) \(suffixes[index])"
    }

    /// Parses "12.5 GB", "12,5GB", "1,024 MB". Returns nil when the unit is missing.
    public static func parse(_ text: String) -> Int64? {
        guard let match = firstAmount(in: text) else { return nil }
        return match.bytes
    }

    struct Amount {
        let bytes: Int64
        let range: Range<String.Index>
    }

    static let amountPattern = #"(\d{1,3}(?:,\d{3})+(?:\.\d+)?|\d+(?:[.,]\d+)?)\s*(TB|GB|MB|KB)(?![A-Za-z])"#

    static func amounts(in text: String) -> [Amount] {
        guard let regex = try? NSRegularExpression(pattern: amountPattern, options: .caseInsensitive) else { return [] }
        let full = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: full).compactMap { match in
            guard let whole = Range(match.range, in: text),
                  let numberRange = Range(match.range(at: 1), in: text),
                  let unitRange = Range(match.range(at: 2), in: text),
                  let number = number(String(text[numberRange])) else { return nil }
            let multiplier: Double
            switch text[unitRange].uppercased() {
            case "TB": multiplier = 1e12
            case "GB": multiplier = 1e9
            case "MB": multiplier = 1e6
            default: multiplier = 1e3
            }
            let bytes = number * multiplier
            guard bytes < 1e17 else { return nil }
            return Amount(bytes: Int64(bytes.rounded()), range: whole)
        }
    }

    static func firstAmount(in text: String) -> Amount? { amounts(in: text).first }

    /// "1,024" or "1,024.5" are grouped thousands; "12,5" is a decimal comma.
    static func number(_ raw: String) -> Double? {
        if raw.range(of: #"^\d{1,3}(,\d{3})+(\.\d+)?$"#, options: .regularExpression) != nil {
            return Double(raw.replacingOccurrences(of: ",", with: ""))
        }
        return Double(raw.replacingOccurrences(of: ",", with: "."))
    }
}
