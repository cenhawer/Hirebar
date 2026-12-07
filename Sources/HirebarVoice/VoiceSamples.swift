import AVFoundation
import Foundation
import HirebarApplication

public struct VoiceSamples: Sendable {
    let measure: @Sendable (URL) async -> TimeInterval?

    public init(measure: @escaping @Sendable (URL) async -> TimeInterval? = VoiceSamples.duration) {
        self.measure = measure
    }

    public static func duration(of file: URL) async -> TimeInterval? {
        guard let duration = try? await AVURLAsset(url: file).load(.duration), duration.isNumeric else { return nil }
        return duration.seconds
    }

    public func totalSeconds(_ files: [URL]) async -> Int {
        var total: TimeInterval = 0
        for file in files { total += await measure(file) ?? 0 }
        return Int(total.rounded())
    }

    func validate(_ files: [URL], minimum: Int, maximum: Int) async throws(VoiceFailure) {
        let seconds = await totalSeconds(files)
        if seconds < minimum { throw .sampleTooShort(seconds: seconds, minimum: minimum) }
        if seconds > maximum { throw .sampleTooLong(seconds: seconds, maximum: maximum) }
    }
}
