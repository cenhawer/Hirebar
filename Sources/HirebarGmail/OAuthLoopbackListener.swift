import Foundation
import Network

final class OAuthLoopbackListener: @unchecked Sendable {
    let listener: NWListener
    let port: UInt16
    private var continuation: CheckedContinuation<String?, Never>?
    private var resumed = false
    private var expectedState = ""

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredInterfaceType = .loopback
        let listener = try NWListener(using: parameters, on: .any)
        self.listener = listener
        listener.start(queue: .main)
        var assignedPort: UInt16 = 0
        let deadline = Date().addingTimeInterval(2)
        while assignedPort == 0, Date() < deadline {
            if let port = listener.port?.rawValue { assignedPort = port }
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        guard assignedPort != 0 else {
            listener.cancel()
            throw CocoaError(.featureUnsupported)
        }
        port = assignedPort
    }

    func cancel() {
        listener.cancel()
    }

    func waitForCode(expectedState: String, timeout: TimeInterval) async -> String? {
        self.expectedState = expectedState
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(with: nil)
            }
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self, let data, let request = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }
            let (code, state) = Self.parseCallback(request)
            Self.respond(on: connection)
            if let code, state == self.expectedState {
                self.finish(with: code)
            }
        }
    }

    private func finish(with code: String?) {
        guard !resumed else { return }
        resumed = true
        listener.cancel()
        continuation?.resume(returning: code)
        continuation = nil
    }

    static func parseCallback(_ request: String) -> (code: String?, state: String?) {
        guard let line = request.split(separator: "\r\n").first, let path = line.split(separator: " ").dropFirst().first,
            let components = URLComponents(string: String(path))
        else { return (nil, nil) }
        let items = components.queryItems ?? []
        return (items.first { $0.name == "code" }?.value, items.first { $0.name == "state" }?.value)
    }

    static func respond(on connection: NWConnection) {
        let body = "Ya puedes cerrar esta pestaña y volver a Hirebar."
        let response = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
}
