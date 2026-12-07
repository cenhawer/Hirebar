import Foundation

public enum ChatDestination: String, CaseIterable, Codable, Sendable {
    case work = "trabajo"
    case social = "redes"

    public static func of(_ agent: AgentKind) -> ChatDestination {
        agent == .content ? .social : .work
    }

    public static func of(_ mode: Mode) -> ChatDestination {
        of(AgentKind.owner(of: mode))
    }
}
