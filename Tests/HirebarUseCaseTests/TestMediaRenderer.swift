import Foundation
import HirebarApplication
import HirebarDomain

final class TestMediaRenderer: MediaRenderer {
    var audio = AudioCheck.accepted
    var voicedVideo: URL?
    var narration: String?
    var preview: URL?
    private(set) var preparedSlides: [String] = []
    private(set) var recordings: [URL] = []
    private(set) var previews: [String] = []

    func prepareSlides(for account: ContentAccount) { preparedSlides.append(account.id) }
    func renderSlides(for account: ContentAccount, completion: @escaping SlidesCompletion) {
        completion([], 0)
    }
    func renderVideoPreview(
        for account: ContentAccount, completion: @escaping VideoCompletion
    ) {
        previews.append(account.id)
        completion(preview, nil)
    }
    func renderVideoWithVoice(
        for account: ContentAccount, recording: URL, completion: @escaping VideoCompletion
    ) {
        recordings.append(recording)
        completion(voicedVideo, voicedVideo == nil ? "sin detalle" : nil)
    }
    func readingScript(for account: ContentAccount) -> String? { narration.map { "Guion para grabar: \($0)" } }
    func narrationText(for account: ContentAccount) -> String? { narration }
    func renderCVs(for profile: Profile, completion: @escaping CVCompletion) {
        completion(CVRenderResult())
    }
    func audioCheck(bytes: Int?, seconds: Int?) -> AudioCheck { audio }
    func maxAudioBytes() -> Int? { nil }
}
