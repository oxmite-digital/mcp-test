/// A recognized text box in normalized image coordinates, origin bottom-left.
public struct TextBox: Sendable {
    public let text: String
    public let confidence: Double
    public let minX: Double
    public let midY: Double
    public let height: Double

    public init(text: String, confidence: Double, minX: Double, midY: Double, height: Double) {
        self.text = text
        self.confidence = confidence
        self.minX = minX
        self.midY = midY
        self.height = height
    }
}

/// Joins boxes on the same visual row ("WhatsApp" … "14 GB") in reading order.
public enum RowAssembler {
    public static func lines(from boxes: [TextBox]) -> [RecognizedLine] {
        var rows: [[TextBox]] = []
        for box in boxes.sorted(by: { $0.midY > $1.midY }) {
            if let first = rows.last?.first, abs(first.midY - box.midY) < min(first.height, box.height) * 0.5 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows.map { row in
            let ordered = row.sorted { $0.minX < $1.minX }
            return RecognizedLine(ordered.map(\.text).joined(separator: " "),
                                  confidence: ordered.map(\.confidence).min() ?? 0)
        }
    }
}
