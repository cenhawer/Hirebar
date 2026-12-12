import Foundation
import HirebarDomain

extension Controller {
    func deliverVideo(_ account: ContentAccount, notes: [String], ask: String) {
        guard let voiceId = account.voiceId, let voice else {
            sendPreviewAndScript(account, notes: notes, ask: ask)
            return
        }
        guard let text = media.narrationText(for: account) else {
            fallBackToRecording(account, reason: String(localized: "no encontré el guion del video"), notes: notes, ask: ask)
            return
        }
        let file = account.synthesizedVoice
        Task { [weak self] in
            do {
                try await voice.synthesize(text, voiceId: voiceId, to: file)
            } catch {
                self?.fallBackToRecording(account, reason: error.explanation, notes: notes, ask: ask)
                return
            }
            self?.narrate(account, recording: file, notes: notes, ask: ask)
        }
    }

    func narrate(_ account: ContentAccount, recording: URL, notes: [String], ask: String) {
        if let problem = audioProblem(bytes: nil, seconds: nil) {
            fallBackToRecording(account, reason: problem, notes: notes, ask: ask)
            return
        }
        media.renderVideoWithVoice(for: account, recording: recording) { [weak self] video, problem in
            guard let video else {
                self?.fallBackToRecording(
                    account, reason: problem ?? String(localized: "sin detalle"), notes: notes, ask: ask)
                return
            }
            self?.notifier(for: .social).sendVideo(video, caption: String(localized: "\(account.title): video narrado con tu voz")) {
                if let text = self?.stores.contentAccounts.videoDescription(account) {
                    self?.reply(to: .social, String(localized: "Descripción del video de \(account.title), lista para copiar:\n\n\(text)"))
                }
                self?.finishPreparation(account, notes: notes, ask: ask)
            }
        }
    }

    func fallBackToRecording(_ account: ContentAccount, reason: String, notes: [String], ask: String) {
        Log(agent: .content).write("Voz clonada de \(account.id) no disponible; vuelve la nota de voz")
        reply(
            to: .social,
            String(localized: "No pude narrar el video con tu voz (\(reason)). Te mando el guion para que lo grabes."))
        sendPreviewAndScript(account, notes: notes, ask: ask)
    }

    func finishPreparation(_ account: ContentAccount, notes: [String], ask: String) {
        guard account.autoPublish else {
            if !notes.isEmpty { reply(to: .social, notes.joined(separator: " ")) }
            let buttons = [
                [(String(localized: "Sí, publicar"), "publicasi:\(account.id)"), (String(localized: "No"), "publicano:\(account.id)")]
            ]
            askPerson(ask, buttons: buttons, to: .social)
            return
        }
        if !notes.isEmpty { reply(to: .social, notes.joined(separator: " ")) }
        reply(to: .social, String(localized: "\(account.title) tiene \"Publicar solo\": lo publico ya y te mando los enlaces."))
        publishVideoFirst(account)
        runScheduled(.linkedInPublish, manual: false, account: account.id)
    }

    func sendPreviewAndScript(_ account: ContentAccount, notes: [String], ask: String) {
        var notes = notes
        media.renderVideoPreview(for: account) { [weak self] video, problem in
            let rest = {
                if let script = self?.media.readingScript(for: account) {
                    self?.stores.runState.setWaitingVoiceAccount(account.id)
                    self?.reply(to: .social, script)
                }
                if let text = self?.stores.contentAccounts.videoDescription(account) {
                    self?.reply(
                        to: .social, String(localized: "Descripción del video de \(account.title), lista para copiar:\n\n\(text)"))
                }
                self?.reply(
                    to: .social,
                    (notes + [ask + String(localized: " El video se sube cuando me mandes tu voz.")]).joined(separator: " "))
            }
            guard let video else {
                notes.append(
                    String(localized: "No salió la vista previa del video: \(problem ?? String(localized: "sin detalle"))."))
                rest()
                return
            }
            self?.notifier(for: .social).sendVideo(
                video, caption: String(localized: "\(account.title): vista previa del video, sin voz")
            ) {
                rest()
            }
        }
    }
}

extension Error {
    var explanation: String {
        (self as? VoiceFailure)?.explanation ?? localizedDescription
    }
}
