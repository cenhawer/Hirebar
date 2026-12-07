import Foundation
import HirebarApplication
import XCTest

@testable import HirebarVoice

class StubProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var responses: [(status: Int, body: Data)] = []
    nonisolated(unsafe) static var requests: [URLRequest] = []
    nonisolated(unsafe) static var bodies: [Data] = []
    nonisolated(unsafe) static var offline = false

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requests.append(request)
        Self.bodies.append(request.httpBody ?? Self.read(request.httpBodyStream))
        if Self.offline {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let (status, body) = Self.responses.isEmpty ? (200, Data()) : Self.responses.removeFirst()
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func read(_ stream: InputStream?) -> Data {
        guard let stream else { return Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

final class KeyStore: SecretStore, @unchecked Sendable {
    var values: [String: String] = [:]
    func secret(for account: String) -> String? { values[account] }
    func save(_ secret: String, for account: String) -> Bool {
        values[account] = secret
        return true
    }
    func delete(_ account: String) -> Bool {
        values[account] = nil
        return true
    }
}

final class ElevenLabsVoiceTests: XCTestCase {
    static let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Resources")
    let key = "sk_prueba"
    var settings: VoiceSettings!
    var secrets: KeyStore!
    var folder: URL!

    override func setUpWithError() throws {
        settings = try VoiceSettings.decode(Data(contentsOf: Self.resources.appendingPathComponent("voz.json")))
        secrets = KeyStore()
        secrets.values[settings.cuentaLlavero] = key
        StubProtocol.responses = []
        StubProtocol.requests = []
        StubProtocol.bodies = []
        StubProtocol.offline = false
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-elevenlabs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    func voice(seconds: TimeInterval = 90) -> ElevenLabsVoice {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return ElevenLabsVoice(
            secrets: secrets, settings: settings, session: URLSession(configuration: configuration),
            samples: VoiceSamples(measure: { _ in seconds }))
    }

    func testCheckingTheKeyCallsTheUserEndpointWithTheKeyHeader() async throws {
        let result = await voice().checkKey("sk_nueva")
        XCTAssertNoThrow(try result.get())
        let request = try XCTUnwrap(StubProtocol.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.absoluteString, "https://api.elevenlabs.io/v1/user")
        XCTAssertEqual(request.value(forHTTPHeaderField: "xi-api-key"), "sk_nueva")
    }

    func testCreatingAVoiceSendsTheSamplesAsRepeatedFilesFields() async throws {
        let sample = folder.appendingPathComponent("grabacion.oga")
        try Data("audio-1".utf8).write(to: sample)
        StubProtocol.responses = [(200, Data(#"{"voice_id": "abc123", "requires_verification": false}"#.utf8))]
        let id = try await voice().createVoice(name: "VM Software", samples: [sample, sample])
        XCTAssertEqual(id, "abc123")
        let request = try XCTUnwrap(StubProtocol.requests.first)
        XCTAssertEqual(request.url?.path, "/v1/voices/add")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        let body = try XCTUnwrap(String(bytes: try XCTUnwrap(StubProtocol.bodies.first), encoding: .utf8))
        XCTAssertEqual(body.components(separatedBy: "name=\"files\"; filename=\"grabacion.oga\"").count - 1, 2)
        XCTAssertTrue(body.contains("Content-Type: audio/ogg"))
        XCTAssertTrue(body.contains("name=\"name\"\r\n\r\nVM Software"))
    }

    func testSamplesOutsideTheConfiguredLengthAreRejectedBeforeUploading() async {
        do {
            _ = try await voice(seconds: 20).createVoice(name: "VM", samples: [folder.appendingPathComponent("a.m4a")])
            XCTFail("debía rechazar la muestra corta")
        } catch {
            XCTAssertEqual(error, .sampleTooShort(seconds: 20, minimum: settings.muestraMinimaSegundos))
        }
        do {
            _ = try await voice(seconds: 400).createVoice(name: "VM", samples: [folder.appendingPathComponent("a.m4a")])
            XCTFail("debía rechazar la muestra larga")
        } catch {
            XCTAssertEqual(error, .sampleTooLong(seconds: 400, maximum: settings.muestraMaximaSegundos))
        }
        XCTAssertTrue(StubProtocol.requests.isEmpty)
    }

    func testSynthesisSendsTheModelAndSettingsAndWritesTheAudio() async throws {
        StubProtocol.responses = [(200, Data("mp3-bytes".utf8))]
        let file = folder.appendingPathComponent("video/voz.mp3")
        try await voice().synthesize("Hola, esto es una prueba.", voiceId: "abc123", to: file)
        XCTAssertEqual(try Data(contentsOf: file), Data("mp3-bytes".utf8))
        let request = try XCTUnwrap(StubProtocol.requests.first)
        XCTAssertEqual(request.url?.path, "/v1/text-to-speech/abc123")
        XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, settings.formato)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(StubProtocol.bodies.first)) as? [String: Any])
        XCTAssertEqual(json["model_id"] as? String, settings.modelo)
        XCTAssertEqual(json["text"] as? String, "Hola, esto es una prueba.")
        let voiceSettings = try XCTUnwrap(json["voice_settings"] as? [String: Any])
        XCTAssertEqual(voiceSettings["similarity_boost"] as? Double, settings.similitud)
    }

    func testAFailedSynthesisLeavesNoPartialFile() async {
        StubProtocol.responses = [(500, Data())]
        let file = folder.appendingPathComponent("voz.mp3")
        do {
            try await voice().synthesize("Hola", voiceId: "abc123", to: file)
            XCTFail("debía fallar")
        } catch {
            XCTAssertEqual(error, .unavailable)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testErrorsAreMappedWithoutExposingTheKey() {
        XCTAssertEqual(ElevenLabsVoice.failure(status: 401, body: Data(#"{"detail":{"status":"invalid_api_key"}}"#.utf8)), .invalidKey)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 401, body: Data(#"{"detail":{"status":"quota_exceeded"}}"#.utf8)), .quotaExceeded)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 402, body: Data()), .quotaExceeded)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 429, body: Data("too many".utf8)), .unavailable)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 429, body: Data("insufficient credits".utf8)), .quotaExceeded)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 503, body: Data()), .unavailable)
        XCTAssertEqual(ElevenLabsVoice.failure(status: 422, body: Data()), .unexpected(status: 422))
        XCTAssertFalse(VoiceFailure.invalidKey.explanation.contains(key))
    }

    func testWithoutAKeyNothingIsSentAndOfflineIsUnavailable() async {
        secrets.values = [:]
        do {
            try await voice().synthesize("Hola", voiceId: "abc", to: folder.appendingPathComponent("v.mp3"))
            XCTFail("debía pedir la clave")
        } catch {
            XCTAssertEqual(error, .missingKey)
        }
        XCTAssertTrue(StubProtocol.requests.isEmpty)
        secrets.values[settings.cuentaLlavero] = key
        StubProtocol.offline = true
        let result = await voice().checkKey(key)
        guard case .failure(.unavailable) = result else { return XCTFail("sin red debía ser no disponible") }
    }

    func testDeletingAVoiceThatNoLongerExistsCountsAsDone() async throws {
        StubProtocol.responses = [(404, Data())]
        try await voice().deleteVoice("abc123")
        XCTAssertEqual(StubProtocol.requests.first?.httpMethod, "DELETE")
        XCTAssertEqual(StubProtocol.requests.first?.url?.path, "/v1/voices/abc123")
    }
}
