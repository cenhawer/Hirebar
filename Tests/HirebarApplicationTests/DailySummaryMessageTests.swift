import HirebarApplication
import HirebarDomain
import XCTest

final class DailySummaryMessageTests: XCTestCase {
    func testADayWithActivityListsTotalsByPortalAndWeek() {
        let today = DailySummarySnapshot(jobsByPortal: ["LinkedIn": 3], freelanceByPortal: ["Workana": 1], replies: 2)
        let week = DailySummarySnapshot(jobsByPortal: ["LinkedIn": 10, "Computrabajo": 2], freelanceByPortal: [:], replies: 2)
        let text = DailySummaryMessage.build(
            today: today, week: week, postulaTuPending: 4, pausedAgents: [], claudeFailedToday: 0)
        XCTAssertFalse(text.contains("⚠️"))
        XCTAssertTrue(text.contains("LinkedIn 3"))
        XCTAssertTrue(text.contains("LinkedIn 10"))
        XCTAssertTrue(text.contains("Computrabajo 2"))
        XCTAssertTrue(text.contains("Workana 1"))
        XCTAssertTrue(text.contains("2"))
        XCTAssertTrue(text.contains("4"))
    }

    func testADayWithNoActivityOpensWithAWarningAndTheMostLikelyCause() {
        let empty = DailySummarySnapshot(jobsByPortal: [:], freelanceByPortal: [:], replies: 0)
        let text = DailySummaryMessage.build(
            today: empty, week: empty, postulaTuPending: 0, pausedAgents: [], claudeFailedToday: 0)
        XCTAssertTrue(text.hasPrefix("⚠️"))
        XCTAssertTrue(text.contains("nada pasó los filtros") || text.contains("no encontraron nada nuevo"))
    }

    func testAPausedAgentIsTheProbableCauseOverAnythingElse() {
        let empty = DailySummarySnapshot(jobsByPortal: [:], freelanceByPortal: [:], replies: 0)
        let text = DailySummaryMessage.build(
            today: empty, week: empty, postulaTuPending: 0, pausedAgents: ["empleo"], claudeFailedToday: 3)
        XCTAssertTrue(text.contains("empleo") && text.contains("pausa"))
    }

    func testPausedAgentAndFailedSessionAreBothReportedTogether() {
        let empty = DailySummarySnapshot(jobsByPortal: [:], freelanceByPortal: [:], replies: 0)
        let text = DailySummaryMessage.build(
            today: empty, week: empty, postulaTuPending: 0, pausedAgents: ["empleo"], claudeFailedToday: 2)
        XCTAssertTrue(text.contains("empleo") && text.contains("pausa"))
        XCTAssertTrue(text.contains("Claude Code falló"))
    }

    func testAFailedClaudeSessionIsReportedEvenOnAnActiveDay() {
        let today = DailySummarySnapshot(jobsByPortal: ["LinkedIn": 1], freelanceByPortal: [:], replies: 0)
        let text = DailySummaryMessage.build(
            today: today, week: today, postulaTuPending: 0, pausedAgents: [], claudeFailedToday: 2)
        XCTAssertTrue(text.contains("2"))
        XCTAssertFalse(text.hasPrefix("⚠️"))
    }
}
