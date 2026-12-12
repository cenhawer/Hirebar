import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication

final class NetworkCatalogTests: XCTestCase {
    static let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Resources/redes.json")

    func catalogData(_ change: (inout [String: Any]) -> Void) throws -> Data {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.file)) as? [String: Any])
        change(&object)
        return try JSONSerialization.data(withJSONObject: object)
    }

    func testTheBundledCatalogHasTheFourCompanyNetworks() throws {
        let catalog = try NetworkCatalog.decode(Data(contentsOf: Self.file))
        XCTAssertEqual(catalog.networks.map(\.rawValue), ["instagram", "linkedin", "youtube", "tiktok"])
        XCTAssertGreaterThan(catalog.unpublishWindow, 0)
        let tiktok = ContentNetwork(rawValue: "tiktok")
        XCTAssertEqual(catalog.formats(of: tiktok), [.video, .post])
        XCTAssertTrue(catalog.isOptional(.post, on: tiktok))
        XCTAssertFalse(catalog.isOptional(.video, on: tiktok))
        XCTAssertEqual(catalog.network(named: "TikTok"), tiktok)
        XCTAssertNil(catalog.network(named: "facebook"))
    }

    func testProfileLinksUseTheTemplateOrTheLinkThePersonWrote() throws {
        let catalog = try NetworkCatalog.decode(Data(contentsOf: Self.file))
        XCTAssertEqual(catalog.profileURL(of: ContentNetwork(rawValue: "tiktok"), handle: "@vm"), "https://www.tiktok.com/@vm")
        XCTAssertEqual(
            catalog.profileURL(of: ContentNetwork(rawValue: "linkedin"), handle: "linkedin.com/company/vm-software-solution"),
            "https://linkedin.com/company/vm-software-solution")
        XCTAssertEqual(
            catalog.profileURL(of: ContentNetwork(rawValue: "linkedin"), handle: "cenhawer"),
            "https://www.linkedin.com/in/cenhawer")
        XCTAssertEqual(
            catalog.profileURL(of: ContentNetwork(rawValue: "linkedin"), handle: "@cenhawer"),
            "https://www.linkedin.com/in/cenhawer")
    }

    func testAnInvalidCatalogIsRejected() throws {
        let repeated = try catalogData { object in
            var networks = object["redes"] as? [[String: Any]] ?? []
            networks.append(networks[0])
            object["redes"] = networks
        }
        XCTAssertThrowsError(try NetworkCatalog.decode(repeated)) { XCTAssertEqual($0 as? ResourceFailure, .invalidValues) }
        let noWindow = try catalogData { $0["ventanaBorrarHoras"] = 0 }
        XCTAssertThrowsError(try NetworkCatalog.decode(noWindow)) { XCTAssertEqual($0 as? ResourceFailure, .invalidValues) }
        let newer = try catalogData { $0["schemaVersion"] = 2 }
        XCTAssertThrowsError(try NetworkCatalog.decode(newer)) { XCTAssertEqual($0 as? ResourceFailure, .unsupportedVersion(2)) }
    }

    func testVoiceSettingsRejectSampleLimitsOutOfOrder() throws {
        let url = Self.file.deletingLastPathComponent().appendingPathComponent("voz.json")
        let settings = try VoiceSettings.decode(Data(contentsOf: url))
        XCTAssertLessThan(settings.muestraMinimaSegundos, settings.muestraMaximaSegundos)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        object["muestraMinimaSegundos"] = 200
        XCTAssertThrowsError(try VoiceSettings.decode(JSONSerialization.data(withJSONObject: object))) {
            XCTAssertEqual($0 as? ResourceFailure, .invalidValues)
        }
    }
}
