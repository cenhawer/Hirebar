import CryptoKit
import Foundation
import HirebarApplication
import HirebarDomain
import XCTest

@testable import HirebarStorage

final class ResumeFilesTests: XCTestCase {
    nonisolated static let home = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-resumes-\(UUID().uuidString)")

    override static func setUp() {
        setenv("HIREBAR_HOME", home.path, 1)
    }

    override static func tearDown() {
        try? FileManager.default.removeItem(at: home)
    }

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: Paths.workspace, withIntermediateDirectories: true)
    }

    func testAttachmentsCarryTheRealHashOfEachExistingPdf() throws {
        let variant = CVVariant(id: "backend", title: "Backend", file: "backend", focus: [])
        let pdf = Paths.workspaceFile("backend.pdf")
        try Data("contenido falso".utf8).write(to: pdf)
        let expectedHash = SHA256.hash(data: try Data(contentsOf: pdf)).map { String(format: "%02x", $0) }.joined()

        let attachments = ResumeFiles.attachments(for: Profile(skills: [], cvVariants: [variant]))

        XCTAssertEqual(attachments.count, 1)
        XCTAssertEqual(attachments.first?.fileReference, "sha256:\(expectedHash):\(pdf.path)")
    }

    func testVariantsWithoutAGeneratedPdfAreSkipped() {
        let variant = CVVariant(id: "techlead", title: "Tech Lead", file: "techlead", focus: [])
        let attachments = ResumeFiles.attachments(for: Profile(skills: [], cvVariants: [variant]))
        XCTAssertTrue(attachments.isEmpty)
    }
}
