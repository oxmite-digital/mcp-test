import XCTest
@testable import StorageFixCore

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func snapshot(_ available: Int64, at offset: TimeInterval = 0, total: Int64 = 128_000_000_000) -> StorageSnapshot {
    StorageSnapshot(timestamp: now.addingTimeInterval(offset), totalBytes: total, availableBytes: available)!
}

final class CapacityTests: XCTestCase {
    func testInvalidReadingsAreNeverCreated() {
        XCTAssertNil(StorageSnapshot(timestamp: now, totalBytes: nil, availableBytes: 1))
        XCTAssertNil(StorageSnapshot(timestamp: now, totalBytes: 10, availableBytes: nil))
        XCTAssertNil(StorageSnapshot(timestamp: now, totalBytes: 0, availableBytes: 0))
        XCTAssertNil(StorageSnapshot(timestamp: now, totalBytes: 10, availableBytes: 11))
        XCTAssertNil(StorageSnapshot(timestamp: now, totalBytes: 10, availableBytes: -1))
    }

    func testChangeIsSignedAndCanBeNegativeOrZero() {
        let before = snapshot(10_000_000_000)
        XCTAssertEqual(CapacityChange(before: before, after: snapshot(8_000_000_000, at: 60))?.summary(), "2 GB less available")
        XCTAssertEqual(CapacityChange(before: before, after: snapshot(11_500_000_000, at: 60))?.summary(), "1.5 GB more available")
        XCTAssertEqual(CapacityChange(before: before, after: snapshot(10_000_000_000, at: 60))?.summary(), "No change in available space")
        XCTAssertNil(CapacityChange(before: before, after: nil))
    }

    func testAmountsNormalizeUnitsAndLocaleDecimals() {
        XCTAssertEqual(ByteText.parse("12.5 GB"), 12_500_000_000)
        XCTAssertEqual(ByteText.parse("12,5GB"), 12_500_000_000)
        XCTAssertEqual(ByteText.parse("1,024 MB"), 1_024_000_000)
        XCTAssertEqual(ByteText.parse("1 tb"), 1_000_000_000_000)
        XCTAssertNil(ByteText.parse("12.5"))
        XCTAssertEqual(ByteText.format(128_000_000_000), "128 GB")
    }
}

final class ParserTests: XCTestCase {
    func testDeviceScreen() {
        let result = ScreenshotParser.parse([
            .init("iPhone Storage"), .init("119.2 GB of 128 GB Used"), .init("WhatsApp"), .init("14.3 GB"), .init("System Data 22 GB"),
        ])
        XCTAssertEqual(result.scope, .device)
        XCTAssertEqual(result.figures.map(\.label), ["Used", "Total", "WhatsApp", "System Data"])
        XCTAssertTrue(result.figures.allSatisfy { $0.source == .screenshot })
        XCTAssertTrue(result.flags.isEmpty)
    }

    func testScopesStaySeparate() {
        XCTAssertEqual(ScreenshotParser.parse([.init("iCloud Storage"), .init("4.8 GB of 5 GB Used")]).scope, .iCloud)
        XCTAssertEqual(ScreenshotParser.parse([.init("Manage storage"), .init("Chats"), .init("Family 2 GB")]).scope, .whatsApp)
    }

    func testFlags() {
        XCTAssertEqual(ScreenshotParser.parse([.init("Dinner at 8")]).flags, [.unrelated])
        XCTAssertTrue(ScreenshotParser.parse([.init("iPhone Storage"), .init("Photos 3 GB", confidence: 0.3)]).flags.contains(.lowConfidence))
        XCTAssertTrue(ScreenshotParser.parse([.init("iPhone Storage"), .init("14"), .init("Photos 3 GB")]).flags.contains(.missingUnit))
        XCTAssertTrue(ScreenshotParser.parse([.init("iPhone Storage"), .init("3 GB")]).flags.contains(.ambiguousLabel))
        XCTAssertTrue(ScreenshotParser.parse([.init("iPhone Storage"), .init("130 GB of 128 GB Used")]).flags.contains(.conflictingTotals))
        XCTAssertTrue(ScreenshotParser.parse([.init("iPhone Storage"), .init("10 GB of 64 GB Used"), .init("Photos 90 GB")]).flags.contains(.outOfRange))
    }

    func testUserEditsOverrideOCR() {
        let figure = StorageFigure(scope: .device, label: "Photos", bytes: 3, source: .screenshot)
        XCTAssertEqual(figure.edited(label: "Photos", bytes: 3).source, .screenshot)
        XCTAssertEqual(figure.edited(label: "Photos", bytes: 4).source, .userEntry)
    }
}

final class PlanTests: XCTestCase {
    private var engine: RuleEngine { RuleEngine(ruleSet: try! RuleSet.bundled()) }

    func testBackupFailureComesFirst() {
        let plan = engine.plan(for: .init(concerns: [.iCloudFull, .backupFailed]), now: now)
        XCTAssertEqual(plan.actions.prefix(2).map(\.id), ["backup-failed", "icloud-full"])
    }

    func testFullDeviceWithLargeWhatsAppStartsThere() {
        let figure = StorageFigure(scope: .device, label: "WhatsApp", bytes: 14_000_000_000, source: .userEntry)
        let plan = engine.plan(for: .init(concerns: [.deviceFull], figures: [figure]), now: now)
        XCTAssertEqual(plan.actions.first?.id, "whatsapp-media")
        XCTAssertTrue(plan.actions.contains { $0.isQuickClean })
    }

    func testNoInputGivesOnlyGeneralGuidance() {
        XCTAssertEqual(engine.plan(for: .init(), now: now).actions.map(\.id), ["general"])
    }

    func testEveryActionHasReasonAndResolvableGuide() throws {
        let library = try ContentLibrary.bundled()
        for rule in engine.ruleSet.rules {
            XCTAssertFalse(rule.reason.isEmpty)
            if let id = rule.guideID { XCTAssertNotNil(library.guide(id), id) }
        }
        XCTAssertTrue(library.articles.allSatisfy { $0.guideID.map { library.guide($0) != nil } ?? true })
        XCTAssertTrue(library.guides.allSatisfy { !$0.steps.isEmpty && !$0.fallback.isEmpty && !$0.sourceURL.isEmpty })
    }

    func testResumeSkipAndPersistence() throws {
        var plan = engine.plan(for: .init(concerns: [.deviceFull]), now: now)
        let second = plan.actions[1].id
        plan.update(second, state: .inProgress, stepIndex: 2)
        let restored = try JSONDecoder().decode(FixPlan.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(restored, plan)
        XCTAssertEqual(restored.nextAction?.id, second)
        for action in plan.actions { plan.update(action.id, state: .skipped) }
        XCTAssertTrue(plan.isFinished)
        XCTAssertNil(plan.nextAction)
    }

    func testHelpSearch() throws {
        let library = try ContentLibrary.bundled()
        XCTAssertEqual(library.search("backup failed").first?.id, "ic-failed")
        XCTAssertTrue(library.search("zzzz").isEmpty)
    }
}

final class AssistantTests: XCTestCase {
    func testMissingChatsStopCleanup() {
        let advice = WhatsAppAdvisor.advise(goal: .freeSpace, backedUp: .no, chatsMissing: true)
        XCTAssertEqual(advice.guideIDs, ["whatsapp-missing"])
    }

    func testUncheckedBackupComesBeforeDeleting() {
        XCTAssertEqual(WhatsAppAdvisor.advise(goal: .freeSpace, backedUp: .unsure, chatsMissing: false).guideIDs,
                       ["whatsapp-backup", "whatsapp-free-up"])
        XCTAssertEqual(WhatsAppAdvisor.advise(goal: .freeSpace, backedUp: .yes, chatsMissing: false).guideIDs, ["whatsapp-free-up"])
        XCTAssertEqual(WhatsAppAdvisor.advise(goal: .shrinkBackup, backedUp: .no, chatsMissing: false).guideIDs, ["whatsapp-backup"])
    }

    func testBackupConfirmedOnlyWithTimestamp() {
        XCTAssertEqual(CompletionReport.backup(userSawTimestamp: .yes), .confirmed)
        XCTAssertEqual(CompletionReport.backup(userSawTimestamp: .no), .pending)
        XCTAssertEqual(CompletionReport.backup(userSawTimestamp: .unsure), .unverified)
    }

    func testSystemDataAlwaysSuggestsRestart() {
        let advice = SystemDataAdvisor.advice(recentlyUpdated: false, criticallyFull: false, persistentWarning: false)
        XCTAssertEqual(advice.count, 1)
        XCTAssertTrue(advice[0].contains("Restart"))
    }
}

final class QuickCleanTests: XCTestCase {
    private let old = now.addingTimeInterval(-40 * 86_400)

    func testCategoriesDoNotOverlap() {
        let filter = CleanupFilter()
        let recording = MediaItem(id: "r", isVideo: true, isScreenRecording: true, byteSize: 500_000_000)
        XCTAssertEqual(MediaClassifier.category(of: recording, filter: filter, now: now), .screenRecordings)
        XCTAssertEqual(MediaClassifier.category(of: .init(id: "s", isScreenshot: true, created: old), filter: filter, now: now), .screenshots)
        XCTAssertNil(MediaClassifier.category(of: .init(id: "n", isScreenshot: true, created: now), filter: filter, now: now))
        XCTAssertEqual(MediaClassifier.category(of: .init(id: "n", isScreenshot: true, created: now),
                                                filter: .init(minimumScreenshotAgeDays: nil), now: now), .screenshots)
        XCTAssertNil(MediaClassifier.category(of: .init(id: "p"), filter: filter, now: now))
    }

    func testUnknownSizeUsesDurationAndStaysUnknown() {
        let long = MediaItem(id: "l", isVideo: true, duration: 90)
        let short = MediaItem(id: "s", isVideo: true, duration: 5)
        XCTAssertEqual(MediaClassifier.category(of: long, filter: .init(), now: now), .largeVideos)
        XCTAssertNil(MediaClassifier.category(of: short, filter: .init(), now: now))
        XCTAssertNil(MediaClassifier.category(of: .init(id: "k", isVideo: true, duration: 90, byteSize: 10), filter: .init(), now: now))
        let total = MediaSelection.knownBytes([long, .init(id: "k", byteSize: 7)])
        XCTAssertEqual(total.bytes, 7)
        XCTAssertEqual(total.unknownCount, 1)
    }

    func testSelectionProtectsFavoritesAndTracksChanges() {
        let items = [MediaItem(id: "a"), MediaItem(id: "f", isFavorite: true)]
        var selection = MediaSelection()
        XCTAssertTrue(selection.ids.isEmpty)
        selection.selectAll(items)
        XCTAssertEqual(selection.ids, ["a"])
        selection.setIncludesFavorites(true, items: items)
        selection.toggle(items[1])
        XCTAssertEqual(selection.ids, ["a", "f"])
        selection.setIncludesFavorites(false, items: items)
        XCTAssertEqual(selection.ids, ["a"])
        selection.reconcile(with: [items[1]])
        XCTAssertTrue(selection.ids.isEmpty)
    }

    func testCancelledOrPartialDeletionIsReportedHonestly() {
        let cancelled = CleanupResult.reconcile(approved: ["a", "b"], stillPresent: ["a", "b"], succeeded: false,
                                                before: nil, after: nil, date: now)
        XCTAssertEqual(cancelled.deletedCount, 0)
        let partial = CleanupResult.reconcile(approved: ["a", "b"], stillPresent: ["b"], succeeded: true,
                                              before: snapshot(1), after: snapshot(1, at: 5), date: now)
        XCTAssertEqual(partial.deletedCount, 1)
        XCTAssertEqual(partial.change?.deltaBytes, 0)
    }

    func testLargeLibrary() {
        let items = (0..<20_000).map { MediaItem(id: "\($0)", isScreenshot: true, created: old) }
        XCTAssertEqual(MediaClassifier.items(items, in: .screenshots, filter: .init(), now: now).count, 20_000)
    }
}

final class ProgressTests: XCTestCase {
    func testTrendNeedsReadingsOnDifferentDays() {
        XCTAssertNil(StorageProgress.trend([snapshot(1)], days: 7, now: now))
        let trend = StorageProgress.trend([snapshot(1_000, at: -3 * 86_400), snapshot(3_000)], days: 7, now: now)
        XCTAssertEqual(trend?.deltaBytes, 2_000)
    }

    func testRecordingAndGoal() {
        XCTAssertTrue(StorageProgress.shouldRecord(snapshot(1), after: nil))
        XCTAssertFalse(StorageProgress.shouldRecord(snapshot(1, at: 60), after: snapshot(1)))
        XCTAssertTrue(StorageProgress.shouldRecord(snapshot(1, at: 7_200), after: snapshot(1)))
        XCTAssertEqual(StorageProgress.goalRemaining(goalBytes: 10, reading: snapshot(4)), 6)
    }
}

final class RowAssemblerTests: XCTestCase {
    func testSameRowIsJoinedInReadingOrder() {
        let lines = RowAssembler.lines(from: [
            TextBox(text: "14 GB", confidence: 0.9, minX: 0.8, midY: 0.501, height: 0.03),
            TextBox(text: "iPhone Storage", confidence: 1, minX: 0.3, midY: 0.9, height: 0.03),
            TextBox(text: "WhatsApp", confidence: 0.4, minX: 0.1, midY: 0.5, height: 0.03),
        ])
        XCTAssertEqual(lines.map(\.text), ["iPhone Storage", "WhatsApp 14 GB"])
        XCTAssertEqual(lines[1].confidence, 0.4)
    }
}
