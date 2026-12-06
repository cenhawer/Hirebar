import Foundation
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class ContentTemplateStoreTests: XCTestCase {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)

    override func setUpWithError() throws {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: home)
    }

    func testStartsEmpty() {
        XCTAssertEqual(ContentTemplateStore.load(), [])
    }

    func testSavingAndLoadingRoundTrips() throws {
        let templates = [
            ContentTemplate(kind: .email, name: "Correo", whenToUse: "cuando", skeleton: "esqueleto"),
            ContentTemplate(kind: .post, name: "Post", whenToUse: "cuando", skeleton: "esqueleto"),
        ]
        try ContentTemplateStore.save(templates)
        XCTAssertEqual(ContentTemplateStore.load(), templates)
    }

    func testOfKindFiltersByKind() throws {
        try ContentTemplateStore.save([
            ContentTemplate(kind: .email, name: "A"),
            ContentTemplate(kind: .post, name: "B"),
        ])
        XCTAssertEqual(ContentTemplateStore.of(kind: .email).map(\.name), ["A"])
        XCTAssertEqual(ContentTemplateStore.of(kind: .post).map(\.name), ["B"])
    }

    func testFindLocatesByID() throws {
        let template = ContentTemplate(kind: .email, name: "A")
        try ContentTemplateStore.save([template])
        XCTAssertEqual(ContentTemplateStore.find(template.id), template)
        XCTAssertNil(ContentTemplateStore.find("otro"))
    }
}
