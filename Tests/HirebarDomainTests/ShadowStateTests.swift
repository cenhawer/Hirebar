import Foundation
import HirebarDomain
import XCTest

final class ShadowStateTests: XCTestCase {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Bogota") ?? .current
        return calendar
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? Date()
    }

    func comparison(_ id: Int, current: RuleVerdictSummary, new: RuleVerdict) -> ShadowComparison {
        ShadowComparison(
            hit: ShadowHit(id: "li:\(id)", title: "Backend \(id)", url: "https://www.linkedin.com/jobs/view/\(id)/", portal: "LinkedIn"),
            current: current, new: new)
    }

    func testUS5TheSummaryIsDueOnDaySevenAtTheConfiguredHourOnlyOnce() {
        var state = ShadowState(startedAt: date(3, 14))
        XCTAssertFalse(state.summaryDue(at: date(8, 20), days: 7, hour: 19, calendar: calendar))
        XCTAssertFalse(state.summaryDue(at: date(9, 18, 59), days: 7, hour: 19, calendar: calendar))
        XCTAssertTrue(state.summaryDue(at: date(9, 19), days: 7, hour: 19, calendar: calendar))
        state.summarySentAt = date(9, 19)
        XCTAssertFalse(state.summaryDue(at: date(10, 19), days: 7, hour: 19, calendar: calendar))
        var active = ShadowState(startedAt: date(3, 14))
        active.activate()
        XCTAssertFalse(active.summaryDue(at: date(9, 19), days: 7, hour: 19, calendar: calendar))
    }

    func testUS5OnlyOffersThatPassWithOneSetAreKeptWithTheDecidingRule() {
        var state = ShadowState(startedAt: date(3, 14))
        state.record(
            [
                comparison(1, current: .fail("híbrida o presencial"), new: .pass(.strong)),
                comparison(2, current: .pass, new: .fail(.e2, "pide inglés")),
                comparison(3, current: .pass, new: .pass(.strong)),
                comparison(4, current: .fail("oferta en inglés"), new: .fail(.e1, "descripción en inglés")),
            ], at: date(4, 10))
        state.record([comparison(1, current: .fail("híbrida o presencial"), new: .pass(.strong))], at: date(5, 10))
        XCTAssertEqual(state.evaluated, 5)
        XCTAssertEqual(state.passCurrent, 2)
        XCTAssertEqual(state.passNew, 3)
        XCTAssertEqual(state.entries.map(\.id), ["li:1", "li:2"])
        XCTAssertEqual(state.entries.map(\.side), [.newOnly, .currentOnly])
        XCTAssertEqual(state.entries[0].reason, "híbrida o presencial")
        XCTAssertEqual(state.entries[1].rule, "E2")
        XCTAssertEqual(state.perWeek(7, until: date(10, 14)), 7)
    }

    func testUS5SamplesAreTheNewestTwentyOfEachSide() {
        var state = ShadowState(startedAt: date(3, 14))
        for index in 1...25 {
            state.record(
                [
                    comparison(index, current: .fail("motivo"), new: .pass(.strong)),
                    comparison(100 + index, current: .pass, new: .fail(.e3, "exige oficina")),
                ], at: date(3, 14).addingTimeInterval(Double(index) * 60))
        }
        XCTAssertEqual(state.sample(.newOnly, size: 20).count, 20)
        XCTAssertEqual(state.sample(.currentOnly, size: 20).count, 20)
        XCTAssertEqual(state.sample(.newOnly, size: 20).first?.id, "li:25")
        state.restart(at: date(10, 19))
        XCTAssertTrue(state.entries.isEmpty)
        XCTAssertEqual(state.mode, .shadow)
    }

    func testUS1TheAgentCanOnlyDiscardWithA2A3OrA4AndTheRestIsAScannerMiss() {
        XCTAssertEqual(AgentDiscard.classify(reason: "A2: pregunta eliminatoria Kotlin"), .agentRule(.a2))
        XCTAssertEqual(AgentDiscard.classify(reason: "a3: inglés obligatorio"), .agentRule(.a3))
        XCTAssertEqual(AgentDiscard.classify(reason: "A4: ya postulada"), .agentRule(.a4))
        XCTAssertEqual(AgentDiscard.classify(reason: "E3: exige 2 días en oficina"), .scannerMiss(.e3))
        XCTAssertEqual(AgentDiscard.classify(reason: "E10: tarjeta profesional"), .scannerMiss(.e10))
        XCTAssertEqual(AgentDiscard.classify(reason: "cargo Arquitecto (regla B)"), .scannerMiss(nil))
        XCTAssertEqual(AgentDiscard.classify(reason: nil), .scannerMiss(nil))
        XCTAssertEqual(ScannerMiss(title: "x", url: "y", rule: nil, reason: "z").rule, ScannerMiss.unknownRule)
        XCTAssertEqual(JobRule.e3.metricKey, "descarte_E3")
    }

    func testTheShadowFileUsesSpanishKeys() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(ShadowState(startedAt: date(3, 14)))
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["modo"] as? String, "sombra")
        XCTAssertNotNil(object["pasanNuevas"])
        XCTAssertEqual(object["schemaVersion"] as? Int, ShadowState.currentSchemaVersion)
    }
}
