import Foundation

public struct PostulaTuEntry: Codable, Sendable, Equatable {
    public let id: String
    public let company: String
    public let title: String
    public let url: String
    public let detectedAt: Date

    public init(id: String, company: String, title: String, url: String, detectedAt: Date) {
        self.id = id
        self.company = company
        self.title = title
        self.url = url
        self.detectedAt = detectedAt
    }
}
