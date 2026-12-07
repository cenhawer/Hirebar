import AVFoundation
import Foundation
import HirebarDomain
import XCTest

@testable import HirebarMedia

final class ReelRendererTests: XCTestCase {
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("hirebar-reel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    func tone(seconds: Double) throws -> URL {
        let url = folder.appendingPathComponent("voz.caf")
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let frames = AVAudioFrameCount(seconds * format.sampleRate)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        for index in 0..<Int(frames) { samples[index] = sin(Float(index) * 0.06) * 0.5 }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
        return url
    }

    func testTheVoiceStartsOnTheFirstFrameOfTheVideo() async throws {
        let composition = AVMutableComposition()
        let total = CMTime(seconds: 2, preferredTimescale: 600)
        try await ReelRenderer.addVoice(try tone(seconds: 1), to: composition, lasting: total)
        let track = try XCTUnwrap(composition.tracks(withMediaType: .audio).first)
        let first = try XCTUnwrap(track.segments.first { !$0.isEmpty })
        XCTAssertEqual(first.timeMapping.target.start, .zero)
        XCTAssertEqual(track.segments.filter(\.isEmpty).count, 0)
    }

    func testTheFirstSceneHasNoCaptionsBecauseItIsTheCover() {
        let account = ContentAccount(id: "empresa", video: true, captions: true)
        XCTAssertFalse(ReelRenderer.showsCaptions(account, scene: 0))
        XCTAssertTrue(ReelRenderer.showsCaptions(account, scene: 1))
        XCTAssertFalse(ReelRenderer.showsCaptions(ContentAccount(id: "empresa", video: true, captions: false), scene: 1))
    }
}
