import Foundation
import StorageFixCore

enum CapacityReader {
    static func read(now: Date = .now) -> StorageSnapshot? {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        return StorageSnapshot(timestamp: now,
                               totalBytes: values.volumeTotalCapacity.map(Int64.init),
                               availableBytes: values.volumeAvailableCapacityForImportantUsage)
    }
}
