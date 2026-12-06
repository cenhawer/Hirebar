import HirebarApplication
import HirebarDomain
import XCTest

final class PostulaTuTests: XCTestCase {
    let moment = Date(timeIntervalSince1970: 1_800_000_000)

    func item(_ id: String, title: String = "Backend", detail: String = "LinkedIn · Acme · remoto") -> BatchItem {
        BatchItem(id: id, platform: "LinkedIn", kind: "strong", title: title, url: "https://example.com/\(id)", detail: detail)
    }

    func verdict(_ itemId: String, outcome: ActionOutcome, reason: String?) -> ActionVerdict {
        let record = ActionRecord(
            itemId: itemId, action: .apply, target: .url("https://example.com/\(itemId)"), outcome: outcome, reason: reason, at: moment)
        return .authorized(record)
    }

    func testDetectOnlyKeepsPendingItemsWithTheCuentaExternaMarker() {
        let verification = ExecutionVerification(
            batch: "e-1",
            unverifiedReason: nil,
            verdicts: [
                verdict("li:1", outcome: .pending, reason: "cuenta externa: pide registrarse en el sitio"),
                verdict("li:2", outcome: .pending, reason: "requiere años que no tiene"),
                verdict("li:3", outcome: .done, reason: nil),
                verdict("li:4", outcome: .pending, reason: "cuenta externamente verificada, no aplica"),
                verdict("li:5", outcome: .pending, reason: "Cuenta externa: con mayúscula y espacio alrededor  "),
            ])
        let items = [item("li:1"), item("li:2"), item("li:3"), item("li:4"), item("li:5")]
        let found = PostulaTu.detect(from: verification, items: items, at: moment)
        XCTAssertEqual(found.map(\.id), ["li:1", "li:5"])
        XCTAssertEqual(found.first?.company, "Acme")
    }

    func testDetectLeavesCompanyEmptyWhenDetailHasNoCompanySegment() {
        let verification = ExecutionVerification(
            batch: "e-1", unverifiedReason: nil,
            verdicts: [verdict("m:1", outcome: .pending, reason: "cuenta externa: pide crear cuenta")])
        let items = [item("m:1", detail: "Magneto · revisar salario")]
        let found = PostulaTu.detect(from: verification, items: items, at: moment)
        XCTAssertEqual(found.first?.company, "")
    }

    func testPendingDropsEntriesOlderThanFiveDaysAndSortsNewestFirst() {
        let old = PostulaTuEntry(
            id: "old", company: "Acme", title: "Backend", url: "https://example.com/old",
            detectedAt: moment.addingTimeInterval(-6 * 86400))
        let recent = PostulaTuEntry(
            id: "recent", company: "Acme", title: "Backend", url: "https://example.com/recent",
            detectedAt: moment.addingTimeInterval(-3600))
        let older = PostulaTuEntry(
            id: "older", company: "Acme", title: "Backend", url: "https://example.com/older",
            detectedAt: moment.addingTimeInterval(-7200))
        let kept = PostulaTu.pending([old, recent, older], at: moment)
        XCTAssertEqual(kept.map(\.id), ["recent", "older"])
    }

    func testDigestIsNilWhenThereIsNothingPending() {
        XCTAssertNil(PostulaTu.digest([]))
    }

    func testDigestListsUpToTenWithAHechoButtonEach() throws {
        let entries = (0..<12).map {
            PostulaTuEntry(
                id: "job:\($0)", company: "Acme", title: "Backend \($0)", url: "https://example.com/\($0)",
                detectedAt: moment.addingTimeInterval(-Double($0) * 60))
        }
        let digest = try XCTUnwrap(PostulaTu.digest(entries))
        XCTAssertEqual(digest.buttons.count, 10)
        XCTAssertEqual(digest.buttons.first?.first?.1, "postulatu:job:0")
        XCTAssertTrue(digest.text.contains("Backend 0"))
        XCTAssertFalse(digest.text.contains("Backend 11"))
    }
}
