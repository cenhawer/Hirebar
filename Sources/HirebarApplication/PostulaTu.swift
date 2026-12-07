import Foundation
import HirebarDomain

public enum PostulaTu {
    public static let reasonMarker = "cuenta externa"
    public static let maxAge: TimeInterval = 5 * 86400
    public static let maxInDigest = 10

    public static func detect(from verification: ExecutionVerification, items: [BatchItem], at now: Date) -> [PostulaTuEntry] {
        verification.verdicts.compactMap { verdict -> PostulaTuEntry? in
            guard let record = verdict.record, record.outcome == .pending,
                let reason = record.reason, matchesReasonMarker(reason),
                let item = items.first(where: { $0.id == record.itemId })
            else { return nil }
            return PostulaTuEntry(id: item.id, company: company(from: item.detail), title: item.title, url: item.url, detectedAt: now)
        }
    }

    static func matchesReasonMarker(_ reason: String) -> Bool {
        reason.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix(reasonMarker + ":")
    }

    static func company(from detail: String) -> String {
        let parts = detail.components(separatedBy: " · ")
        return parts.count > 2 ? parts[1] : ""
    }

    public static func pending(_ all: [PostulaTuEntry], at now: Date) -> [PostulaTuEntry] {
        all.filter { now.timeIntervalSince($0.detectedAt) < maxAge }
            .sorted { $0.detectedAt > $1.detectedAt }
    }

    public static func digest(_ entries: [PostulaTuEntry]) -> (text: String, buttons: ChatButtons)? {
        let shown = Array(entries.prefix(maxInDigest))
        guard !shown.isEmpty else { return nil }
        let lines = shown.map { entry -> String in
            let company = entry.company.isEmpty ? String(localized: "empresa sin identificar") : entry.company
            return "· \(entry.title) · \(company)\n  \(entry.url)"
        }
        let header = String(
            localized:
                "Postula tú · \(shown.count) vacante(s) que no pude enviar solo (pide cuenta/CAPTCHA del sitio):")
        let text = ([header] + lines).joined(separator: "\n")
        let buttons = shown.map { [(String(localized: "Hecho"), "postulatu:\($0.id)")] }
        return (text, buttons)
    }
}
