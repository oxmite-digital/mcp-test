import Foundation
import Observation
import StorageFixCore
import SwiftData
import SwiftUI

@MainActor @Observable
final class AppModel {
    /// Latest valid reading, or nil when the device can't provide one.
    private(set) var snapshot: StorageSnapshot?
    var showsDiagnosis = false

    let library: ContentLibrary
    let engine: RuleEngine

    init() {
        // Bundled content is validated by the package tests.
        library = (try? ContentLibrary.bundled()) ?? ContentLibrary(version: 0, guides: [], articles: [])
        engine = RuleEngine(ruleSet: (try? RuleSet.bundled()) ?? RuleSet(version: 0, rules: []))
    }

    @discardableResult
    func refreshCapacity(_ context: ModelContext) -> StorageSnapshot? {
        snapshot = CapacityReader.read()
        if let snapshot {
            var descriptor = FetchDescriptor<SnapshotRecord>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
            descriptor.fetchLimit = 1
            let last = (try? context.fetch(descriptor))?.first?.snapshot
            if StorageProgress.shouldRecord(snapshot, after: last) {
                context.insert(SnapshotRecord(snapshot))
            }
        }
        return snapshot
    }
}
