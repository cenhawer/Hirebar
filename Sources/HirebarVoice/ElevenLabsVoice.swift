import Foundation
import HirebarApplication

private let log = Log(agent: .content)

public struct ElevenLabsVoice: VoiceSynthesizer {
    static let keyHeader = "xi-api-key"
    static let quotaMarkers = ["quota", "credits"]

    let secrets: SecretStore
    let settings: VoiceSettings
    let session: URLSession
    let samples: VoiceSamples

    public init(secrets: SecretStore, settings: VoiceSettings, session: URLSession? = nil, samples: VoiceSamples = VoiceSamples()) {
        self.secrets = secrets
        self.settings = settings
        self.samples = samples
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = settings.timeout
            self.session = URLSession(configuration: configuration)
        }
    }

    public func checkKey(_ key: String) async -> Result<Void, VoiceFailure> {
        do {
            _ = try await send(request("v1/user", method: "GET", key: key))
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    public func createVoice(name: String, samples files: [URL]) async throws(VoiceFailure) -> String {
        let key = try storedKey()
        try await samples.validate(files, minimum: settings.muestraMinimaSegundos, maximum: settings.muestraMaximaSegundos)
        var form = MultipartForm()
        form.add(field: "name", value: name)
        for file in files {
            let content: Data
            do {
                content = try Data(contentsOf: file)
            } catch {
                log.write("ElevenLabs: no pude leer la muestra \(file.lastPathComponent): \(error.localizedDescription)")
                throw .unexpected(status: 0)
            }
            form.add(file: "files", name: file.lastPathComponent, type: MultipartForm.audioType(of: file), content: content)
        }
        var request = request("v1/voices/add", method: "POST", key: key)
        request.setValue(form.contentType, forHTTPHeaderField: "Content-Type")
        request.httpBody = form.body
        let data = try await send(request)
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let voiceId = object["voice_id"] as? String, !voiceId.isEmpty
        else { throw .unexpected(status: 200) }
        return voiceId
    }

    public func synthesize(_ text: String, voiceId: String, to file: URL) async throws(VoiceFailure) {
        let key = try storedKey()
        let body: [String: Any] = [
            "text": text, "model_id": settings.modelo,
            "voice_settings": ["stability": settings.estabilidad, "similarity_boost": settings.similitud],
        ]
        var request = request(
            "v1/text-to-speech/\(voiceId)", method: "POST", key: key, query: [URLQueryItem(name: "output_format", value: settings.formato)])
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let audio = try await send(request)
        guard !audio.isEmpty else { throw .unexpected(status: 200) }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try audio.write(to: file, options: .atomic)
        } catch {
            throw .unexpected(status: 0)
        }
    }

    public func deleteVoice(_ voiceId: String) async throws(VoiceFailure) {
        let key = try storedKey()
        do {
            _ = try await send(request("v1/voices/\(voiceId)", method: "DELETE", key: key))
        } catch .unexpected(let status) where status == 404 {
            return
        }
    }

    func storedKey() throws(VoiceFailure) -> String {
        guard let key = secrets.secret(for: settings.cuentaLlavero) else { throw .missingKey }
        return key
    }

    func request(_ path: String, method: String, key: String, query: [URLQueryItem] = []) -> URLRequest {
        var components = URLComponents(string: settings.urlBase)
        components?.path = "/" + path.split(separator: "/").map { String($0) }.joined(separator: "/")
        if !query.isEmpty { components?.queryItems = query }
        var request = URLRequest(url: components?.url ?? URL(fileURLWithPath: "/"), timeoutInterval: settings.timeout)
        request.httpMethod = method
        request.setValue(key, forHTTPHeaderField: Self.keyHeader)
        return request
    }

    func send(_ request: URLRequest) async throws(VoiceFailure) -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            log.write("ElevenLabs no respondió (\(request.httpMethod ?? ""))")
            throw .unavailable
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let failure = Self.failure(status: status, body: data)
            log.write("ElevenLabs respondió \(status) (\(request.httpMethod ?? "")): \(failure)")
            throw failure
        }
        return data
    }

    static func failure(status: Int, body: Data) -> VoiceFailure {
        let text = (String(bytes: body, encoding: .utf8) ?? "").lowercased()
        let mentionsQuota = quotaMarkers.contains { text.contains($0) }
        switch status {
        case 401: return mentionsQuota ? .quotaExceeded : .invalidKey
        case 402: return .quotaExceeded
        case 429: return mentionsQuota ? .quotaExceeded : .unavailable
        case 500..<600: return .unavailable
        default: return .unexpected(status: status)
        }
    }
}

struct MultipartForm {
    static let audioTypes = [
        "mp3": "audio/mpeg", "m4a": "audio/mp4", "mp4": "audio/mp4", "wav": "audio/wav", "oga": "audio/ogg", "ogg": "audio/ogg",
    ]

    let boundary = "hirebar-\(UUID().uuidString)"
    private var parts = Data()

    static func audioType(of file: URL) -> String { audioTypes[file.pathExtension.lowercased()] ?? "application/octet-stream" }

    var contentType: String { "multipart/form-data; boundary=\(boundary)" }
    var body: Data { parts + Data("--\(boundary)--\r\n".utf8) }

    mutating func add(field: String, value: String) {
        parts.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(field)\"\r\n\r\n\(value)\r\n".utf8))
    }

    mutating func add(file field: String, name: String, type: String, content: Data) {
        let header =
            "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(field)\"; filename=\"\(name)\"\r\n"
            + "Content-Type: \(type)\r\n\r\n"
        parts.append(Data(header.utf8))
        parts.append(content)
        parts.append(Data("\r\n".utf8))
    }
}
