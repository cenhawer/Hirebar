import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class DailySummaryStoreTests: XCTestCase {
    let moment = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-dailysummary-\(UUID().uuidString)")
        setenv("HIREBAR_HOME", home.path, 1)
        Paths.ensure()
    }

    override func tearDown() {
        unsetenv("HIREBAR_HOME")
    }

    func testRecordSentGroupsByModeAndPlatform() {
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-1", itemId: "li:1", at: moment)
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-1", itemId: "li:2", at: moment)
        DailySummaryStore.recordSent(mode: .jobs, platform: "Computrabajo", batch: "e-1", itemId: "c:1", at: moment)
        DailySummaryStore.recordSent(mode: .freelance, platform: "Workana", batch: "f-1", itemId: "w:1", at: moment)
        let today = DailySummaryStore.today(at: moment)
        XCTAssertEqual(today.jobsByPortal, ["LinkedIn": 2, "Computrabajo": 1])
        XCTAssertEqual(today.freelanceByPortal, ["Workana": 1])
    }

    func testRecordSentIgnoresOtherModes() {
        DailySummaryStore.recordSent(mode: .prospecting, platform: "Acme", batch: "p-1", itemId: "a:1", at: moment)
        XCTAssertEqual(DailySummaryStore.today(at: moment).jobsByPortal, [:])
    }

    func testRecordSentNeverCountsTheSameBatchItemTwice() {
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-1", itemId: "li:1", at: moment)
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-1", itemId: "li:1", at: moment)
        XCTAssertEqual(DailySummaryStore.today(at: moment).jobsByPortal, ["LinkedIn": 1])
    }

    func testRecordRepliesAccumulatesPerDay() {
        DailySummaryStore.recordReplies(2, at: moment)
        DailySummaryStore.recordReplies(1, at: moment)
        XCTAssertEqual(DailySummaryStore.today(at: moment).replies, 3)
    }

    func testWeekSumsAllDaysOfTheSameIsoWeek() {
        let monday = moment
        let sameWeek = moment.addingTimeInterval(86400)
        let nextWeek = moment.addingTimeInterval(10 * 86400)
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-1", itemId: "li:1", at: monday)
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-2", itemId: "li:2", at: sameWeek)
        DailySummaryStore.recordSent(mode: .jobs, platform: "LinkedIn", batch: "e-3", itemId: "li:3", at: nextWeek)
        let week = DailySummaryStore.week(at: sameWeek)
        XCTAssertEqual(week.jobsByPortal["LinkedIn"], 2)
    }

    func testOldDaysArePrunedPastTheKeptWindow() {
        for offset in 0..<15 {
            DailySummaryStore.recordSent(
                mode: .jobs, platform: "LinkedIn", batch: "e-\(offset)", itemId: "li:\(offset)",
                at: moment.addingTimeInterval(Double(offset) * 86400))
        }
        XCTAssertLessThanOrEqual(DailySummaryStore.load().count, DailySummaryStore.keptDays)
    }
}
