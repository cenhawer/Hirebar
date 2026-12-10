import Foundation

public enum BrowserAvailability {
    public static let unavailableMarker = "HIREBAR_BROWSER_UNAVAILABLE"

    public static func isUnavailable(_ output: String) -> Bool {
        output.contains(unavailableMarker)
    }
}
