import Foundation

public enum StorageProgress {
    /// A trend needs at least two readings on different days within the window.
    public static func trend(_ readings: [StorageSnapshot], days: Int, now: Date,
                             calendar: Calendar = .current) -> CapacityChange? {
        let start = now.addingTimeInterval(-Double(days) * 86_400)
        let window = readings.filter { $0.timestamp >= start && $0.timestamp <= now }.sorted { $0.timestamp < $1.timestamp }
        guard let first = window.first, let last = window.last,
              !calendar.isDate(first.timestamp, inSameDayAs: last.timestamp) else { return nil }
        return CapacityChange(before: first, after: last)
    }

    /// Avoids filling history with identical readings taken minutes apart.
    public static func shouldRecord(_ reading: StorageSnapshot, after last: StorageSnapshot?) -> Bool {
        guard let last else { return true }
        return reading.timestamp.timeIntervalSince(last.timestamp) >= 3_600
            || abs(reading.availableBytes - last.availableBytes) >= 100_000_000
    }

    public static func goalRemaining(goalBytes: Int64, reading: StorageSnapshot) -> Int64 {
        max(0, goalBytes - reading.availableBytes)
    }
}
