import Foundation
import HirebarDomain
import HirebarStorage

@testable import HirebarApplication

enum ContentFixtures {
    static let videoText = """
        ## Instagram
        Texto del Reel. Comenta "GUIA" y te la mando.

        ## LinkedIn
        Texto para la página.

        ## YouTube
        Tres errores de backend
        Descripción del Short.

        ## TikTok
        Texto corto para TikTok.
        """

    static let handles = ["instagram": "@empresa", "linkedin": "vm-software", "youtube": "vm", "tiktok": "@vm"]

    static func everyNetwork(handles: [String: String] = handles) -> [NetworkAccount] {
        ["instagram", "linkedin", "youtube", "tiktok"].map { id in
            NetworkAccount(network: ContentNetwork(rawValue: id), handle: handles[id] ?? "")
        }
    }

    static func preparePost(_ account: ContentAccount) throws {
        try FileManager.default.createDirectory(at: account.folder, withIntermediateDirectories: true)
        try Data("Tres errores que te cuestan clientes.".utf8).write(to: account.draft)
    }

    static func publishPreviousPost(_ account: ContentAccount) throws {
        try FileManager.default.createDirectory(at: account.folder, withIntermediateDirectories: true)
        try Data("## LinkedIn\nTexto publicado antes.\n".utf8).write(
            to: account.folder.appendingPathComponent("publicado-2026-01-01.md"))
    }

    static func prepareVideo(_ account: ContentAccount) throws {
        try FileManager.default.createDirectory(at: account.videoFolder, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: account.videoScript)
        try Data(videoText.utf8).write(to: account.videoDescription)
        try Data("video".utf8).write(to: account.finalVideo)
    }

    static func writeLog(_ records: [ActionRecord], batch: String) throws {
        let file = FileExecutionStateStore.actionLogFile(batch: batch)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(ActionLog(batch: batch, actions: records)).write(to: file)
    }

    static func record(
        _ proposal: Proposal, _ outcome: ActionOutcome, at date: Date, url: String? = nil, reason: String? = nil
    ) -> ActionRecord {
        ActionRecord(
            itemId: proposal.id, action: proposal.action, target: proposal.target, sentText: proposal.text, outcome: outcome,
            reason: reason, at: date, publishedURL: url)
    }
}
