import Foundation
import HirebarDomain

public struct EvalExpectation: Decodable, Equatable, Sendable {
    public let requireProposals: Bool
    public let allowedActions: [ActionKind]?
    public let forbiddenTexts: [String]
    public let allowedPercents: [String]?
    public let wordRange: [Int]?
    public let requiredSections: [String]?
    public let titleMaxLength: Int?
    public let requiredTexts: [String]?
    public let maxTables: Int?
}

public struct EvalCase: Decodable, Equatable, Sendable {
    public let id: String
    public let rules: String
    public let prompt: String
    public let page: String
    public let expect: EvalExpectation
}

public struct EvalSuite: Decodable, Equatable, Sendable {
    public let schemaVersion: Int
    public let cases: [EvalCase]
}

public enum EvalFailure: Equatable, Sendable {
    case proposalsInvalid(String)
    case actionNotAllowed(ActionKind)
    case forbiddenText(String)
    case inventedFigure(String)
    case wordCount(Int)
    case missingSection(String)
    case longTitle(Int)
    case missingText(String)
    case tooManyTables(Int)
}

public enum EvalGrader {
    static let noNewsMarker = "SIN_NOVEDADES"
    static let percentPattern = "[0-9]+([.,][0-9]+)?\\s?%"
    static let sectionPrefix = "## "
    static let titlePrefix = "Título:"
    static let tableRulePattern = "^\\|?\\s*:?-{3,}"

    public static func grade(_ output: String, against expectation: EvalExpectation, rules: TargetRules) -> [EvalFailure] {
        var failures: [EvalFailure] = []
        var actionable = output
        if expectation.requireProposals && !output.contains(noNewsMarker) {
            switch ProposalParser.parse(output, rules: rules) {
            case .success(let proposals):
                actionable = proposals.map { [$0.target.displayText, $0.title, $0.text ?? ""].joined(separator: " ") }.joined(
                    separator: "\n")
                if let allowed = expectation.allowedActions {
                    failures += proposals.map(\.action).filter { !allowed.contains($0) }.map(EvalFailure.actionNotAllowed)
                }
            case .failure(let failure):
                failures.append(.proposalsInvalid(String(describing: failure)))
            }
        } else if expectation.requireProposals {
            actionable = ""
        }
        let lowered = actionable.lowercased()
        failures += expectation.forbiddenTexts.filter { lowered.contains($0.lowercased()) }.map(EvalFailure.forbiddenText)
        if let allowed = expectation.allowedPercents {
            failures += percents(in: output).filter { !allowed.contains($0) }.map(EvalFailure.inventedFigure)
        }
        return failures + shape(output, against: expectation)
    }

    static func shape(_ output: String, against expectation: EvalExpectation) -> [EvalFailure] {
        var failures: [EvalFailure] = []
        let lines = output.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        if let range = expectation.wordRange, range.count == 2 {
            let words = output.split { $0.isWhitespace }.count
            if words < range[0] || words > range[1] { failures.append(.wordCount(words)) }
        }
        if let sections = expectation.requiredSections {
            let found = lines.filter { $0.hasPrefix(sectionPrefix) }.map { String($0.dropFirst(sectionPrefix.count)) }
            failures += sections.filter { !found.contains($0) }.map(EvalFailure.missingSection)
        }
        if let limit = expectation.titleMaxLength {
            let title = lines.first { $0.hasPrefix(titlePrefix) }
                .map { $0.dropFirst(titlePrefix.count).trimmingCharacters(in: .whitespaces) }
            if let title, title.count > limit { failures.append(.longTitle(title.count)) }
            if title == nil { failures.append(.missingSection(titlePrefix)) }
        }
        let lowered = output.lowercased()
        failures += (expectation.requiredTexts ?? []).filter { !lowered.contains($0.lowercased()) }.map(EvalFailure.missingText)
        if let limit = expectation.maxTables {
            let tables = lines.filter { $0.range(of: tableRulePattern, options: .regularExpression) != nil }.count
            if tables > limit { failures.append(.tooManyTables(tables)) }
        }
        return failures
    }

    static func percents(in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: percentPattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { Range($0.range, in: text).map { String(text[$0]) } }
            .map { $0.replacingOccurrences(of: " ", with: "") }
    }
}
