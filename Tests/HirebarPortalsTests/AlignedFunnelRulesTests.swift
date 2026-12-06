import Foundation
import HirebarDomain
import XCTest

@testable import HirebarApplication
@testable import HirebarPortals

struct FunnelVacancy: Decodable {
    let nombre: String
    let regla: String?
    let titulo: String
    let ubicacion: String
    let portalRemoto: Bool?
    let descripcion: String

    var offer: JobOffer {
        JobOffer(title: titulo, description: descripcion, facts: OfferFacts(location: ubicacion, portalRemote: portalRemoto))
    }
}

struct FunnelFixtures: Decodable {
    let pasan: [FunnelVacancy]
    let salen: [FunnelVacancy]

    static func load() throws -> FunnelFixtures {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/embudo/vacantes.json")
        return try JSONDecoder().decode(FunnelFixtures.self, from: Data(contentsOf: url))
    }
}

final class AlignedFunnelRulesTests: XCTestCase {
    var jobs: JobProfile { RepositoryDefaults.searchProfile.jobs }

    func verdict(_ title: String, _ description: String, location: String = "Colombia", remote: Bool? = true) -> RuleVerdict {
        JobRules.evaluate(
            JobOffer(title: title, description: description, facts: OfferFacts(location: location, portalRemote: remote)), profile: jobs)
    }

    func testSC001VacanciesThatGotAnAnswerPassEveryScannerRule() throws {
        let fixtures = try FunnelFixtures.load()
        XCTAssertEqual(fixtures.pasan.map(\.nombre), ["Zercano App", "Consultec-TI", "Alegra", "CM SoftLutions"])
        for vacancy in fixtures.pasan {
            XCTAssertTrue(
                JobRules.evaluate(vacancy.offer, profile: jobs).passes,
                "\(vacancy.nombre): \(JobRules.evaluate(vacancy.offer, profile: jobs))")
        }
    }

    func testSC002VacanciesThatMustLeaveFailTheirRule() throws {
        let fixtures = try FunnelFixtures.load()
        XCTAssertEqual(fixtures.salen.compactMap(\.regla), ["E6", "E4", "E1", "E2", "E3"])
        for vacancy in fixtures.salen {
            XCTAssertEqual(JobRules.evaluate(vacancy.offer, profile: jobs).rule?.rawValue, vacancy.regla, vacancy.nombre)
        }
    }

    func testUS2TitleOnlyAppliesE5AndEnglishTitlesWithSpanishDescriptionsPass() {
        XCTAssertEqual(JobRules.title("Practicante backend", profile: jobs), .fail(.e5, "practicante"))
        XCTAssertEqual(JobRules.title("Arquitecto de Software", profile: jobs), .pass(.stretch))
        XCTAssertEqual(JobRules.title("Staff Engineer", profile: jobs), .pass(.stretch))
        XCTAssertTrue(JobRules.title("Backend Developer", profile: jobs).passes)
        let nest = "Buscamos backend con NestJS y PostgreSQL para nuestro equipo de producto. Trabajo 100 % remoto desde Colombia."
        XCTAssertEqual(verdict("Backend Developer", nest), .pass(.strong))
        let english = """
            We are looking for a backend engineer with Node.js. You will work with our team and the experience \
            we offer to our customers and partners, and you will own the services we build for the product.
            """
        XCTAssertEqual(verdict("Desarrollador Backend", english).rule, .e1)
    }

    func testUS3RemoteAndPlaceAreReadFromTheTextAndThePortal() {
        let base = "Desarrollador backend con Node.js y NestJS para el equipo de pagos."
        XCTAssertTrue(verdict("Desarrollador Backend", base + " Tendremos reuniones presenciales ocasionales.").passes)
        XCTAssertEqual(verdict("Desarrollador Backend", base + " Modalidad híbrida, 2 días en oficina.").rule, .e3)
        XCTAssertTrue(verdict("Desarrollador Backend", base, location: "Bogotá, Colombia").passes)
        XCTAssertTrue(verdict("Desarrollador Backend", base, location: "América Latina").passes)
        XCTAssertEqual(verdict("Desarrollador Backend", base + " 100 % remota desde Montevideo, Uruguay.", location: "").rule, .e4)
        XCTAssertEqual(verdict("Desarrollador Backend", base, remote: false).rule, .e3)
        XCTAssertEqual(verdict("Desarrollador Backend", base, remote: nil).rule, .e3)
        XCTAssertTrue(verdict("Desarrollador Backend", base + " Trabajo remoto.", remote: nil).passes)
        XCTAssertTrue(verdict("Desarrollador Backend", base + " Modalidad 100 % remoto, no híbrido, sin presencialidad.").passes)
        XCTAssertTrue(verdict("Desarrollador Backend", base + " Beneficios: clases de inglés. Inglés: no requerido.").passes)
    }

    func testUS4OnlyYearsOfExperienceCount() {
        let text = TextTools.normalize("Empresa con 15 años en el mercado. Requisito: 3 años de experiencia en Node.js.")
        XCTAssertEqual(JobRules.yearsRequired(text), 3)
        XCTAssertTrue(
            verdict("Desarrollador Backend", "Empresa con 15 años en el mercado. 3 años de experiencia en Node.js. Remoto.").passes)
        XCTAssertEqual(verdict("Desarrollador Backend", "Node.js y NestJS, mínimo 8 años de experiencia.").rule, .e7)
        XCTAssertEqual(JobRules.yearsRequired(TextTools.normalize("Experiencia mínima de 7 años en .NET")), 7)
        XCTAssertEqual(jobs.maxYearsRequired, 6)
        XCTAssertTrue(
            verdict(
                "Desarrollador Backend",
                "Somos una empresa con más de 20 años de experiencia en el sector. Buscamos backend con Node.js, 3 años "
                    + "de experiencia. Remoto."
            ).passes)
    }

    func testListingRulesCheckSalaryAgeApplicantsAndCard() {
        XCTAssertEqual(JobRules.listing(OfferFacts(ageMinutes: 8 * 1440), profile: jobs)?.rule, .e9)
        XCTAssertEqual(JobRules.listing(OfferFacts(applicants: 201), profile: jobs)?.rule, .e9)
        XCTAssertEqual(JobRules.listing(OfferFacts(salary: "$ 2.000.000"), profile: jobs)?.rule, .e8)
        XCTAssertEqual(JobRules.listing(OfferFacts(maxSalaryUSD: 900), profile: jobs)?.rule, .e8)
        XCTAssertNil(JobRules.listing(OfferFacts(ageMinutes: 6 * 1440, applicants: 40), profile: jobs))
        XCTAssertEqual(verdict("Desarrollador Backend", "Node.js remoto. Se exige tarjeta profesional vigente.").rule, .e10)
        XCTAssertEqual(verdict("Desarrollador Go", "Servicios en Golang y Go para pagos, remoto.").rule, .e6)
    }

    func testUS2ElempleoDecidesRemoteWithThePublishedModalityNotTheTitle() {
        var titles = TitleBlockLog(portal: "elempleo") { _ in }
        let elempleo = ElempleoSource(fetcher: FixtureFetcher(routes: [:]))
        let offer = { (modality: String) in
            ElempleoSource.Offer(
                id: modality, path: "/co/ofertas-trabajo/\(modality)", title: "Desarrollador Backend", company: "Acme", salary: "",
                modality: modality, posted: "Hace 2 horas")
        }
        let remote = elempleo.hit(offer("Remoto"), jobs: jobs, titles: &titles)
        XCTAssertEqual(remote?.facts?.portalRemote, true)
        let unknown = elempleo.hit(offer(""), jobs: jobs, titles: &titles)
        XCTAssertNotNil(unknown)
        XCTAssertNil(unknown?.facts?.portalRemote)
        XCTAssertNotNil(unknown?.facts?.legacyBlock)
        XCTAssertEqual(elempleo.hit(offer("- Hibrido"), jobs: jobs, titles: &titles)?.facts?.portalRemote, false)
    }
}
