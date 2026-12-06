import Foundation
import HirebarDomain

public struct EmailMessage: Sendable {
    public let to: String
    public let subject: String
    public let body: String

    public init(to: String, subject: String, body: String) {
        self.to = to
        self.subject = subject
        self.body = body
    }
}

public enum EmailSendResult: Equatable, Sendable {
    case sent
    case notConnected
    case authExpired
    case rejected(String)
}

public protocol EmailSender: Sendable {
    var isConnected: Bool { get }
    func send(_ message: EmailMessage) async -> EmailSendResult
}
