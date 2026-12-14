import Foundation

enum ChromeTabs {
    struct Tab {
        let id: Int
        let url: String
    }

    static func list() -> [Tab] {
        guard let output = Shell.run("/usr/bin/osascript", ["-e", listScript]) else { return [] }
        return output.split(separator: "\n").compactMap(parse)
    }

    static func close(ids: Set<Int>) {
        guard !ids.isEmpty else { return }
        _ = Shell.run("/usr/bin/osascript", ["-e", closeScript(ids)])
    }

    static func sessionMarker() -> String? {
        guard let pids = Shell.run("/usr/bin/pgrep", ["-x", "Google Chrome"])?.split(separator: "\n").first else { return nil }
        guard let started = Shell.run("/bin/ps", ["-o", "lstart=", "-p", String(pids)])?.trimmingCharacters(in: .whitespacesAndNewlines),
            !started.isEmpty
        else { return nil }
        return "\(pids)|\(started)"
    }

    private static func parse(_ line: Substring) -> Tab? {
        let parts = line.split(separator: "|", maxSplits: 1)
        guard parts.count == 2, let id = Int(parts[0]) else { return nil }
        return Tab(id: id, url: String(parts[1]))
    }

    private static let listScript = """
        tell application "Google Chrome"
            set output to ""
            repeat with w in windows
                repeat with t in tabs of w
                    set output to output & (id of t as text) & "|" & (URL of t) & linefeed
                end repeat
            end repeat
            return output
        end tell
        """

    private static func closeScript(_ ids: Set<Int>) -> String {
        let idList = ids.map(String.init).joined(separator: ", ")
        return """
            tell application "Google Chrome"
                repeat with w in windows
                    try
                        set tabList to tabs of w
                        repeat with t in tabList
                            if (id of t) is in {\(idList)} then close t
                        end repeat
                    end try
                end repeat
            end tell
            """
    }
}
