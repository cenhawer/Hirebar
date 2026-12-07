import Foundation
import HirebarDomain

enum StaggeredPublish {
    static let key = "contenido.carrusel-pendiente"

    static func postTime(after videoTime: Date, policy: EnginePolicy.Scheduler, calendar: Calendar = .current) -> Date {
        let candidate = videoTime.addingTimeInterval(policy.carouselDelay)
        let hour = calendar.component(.hour, from: candidate)
        guard hour >= policy.carruselSilencioDesde || hour < policy.carruselSilencioHasta else { return candidate }
        let late = hour >= policy.carruselSilencioDesde
        let day = late ? calendar.date(byAdding: .day, value: 1, to: candidate) ?? candidate : candidate
        return calendar.date(bySettingHour: policy.carruselHoraAlterna, minute: 0, second: 0, of: day) ?? candidate
    }

    static func only(
        _ format: ContentFormat, for account: ContentAccount, catalog: NetworkCatalog
    ) -> [ContentNetwork: Set<ContentFormat>] {
        var picked: [ContentNetwork: Set<ContentFormat>] = [:]
        for entry in account.publishingNetworks where catalog.formats(of: entry.network).contains(format) {
            picked[entry.network] = [format]
        }
        return picked
    }

    static func firstDue(_ pending: [String: Date], at now: Date) -> String? {
        pending.filter { $0.value <= now }.sorted { $0.value < $1.value }.first?.key
    }

    static func clockText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_CO")
        formatter.dateFormat = "d MMM, HH:mm"
        return formatter.string(from: date)
    }
}

extension Controller {
    func publishVideoFirst(_ account: ContentAccount) {
        let videos = StaggeredPublish.only(.video, for: account, catalog: networks)
        let posts = StaggeredPublish.only(.post, for: account, catalog: networks)
        guard stores.contentAccounts.finalVideo(account) != nil, stores.contentAccounts.draftText(account) != nil,
            !videos.isEmpty, !posts.isEmpty
        else {
            publishOnly[account.id] = nil
            return
        }
        publishOnly[account.id] = videos
        let when = StaggeredPublish.postTime(after: clock.now(), policy: policy.programador)
        var pending = stores.runState.seen(StaggeredPublish.key)
        pending[account.id] = when
        stores.runState.saveSeen(pending, key: StaggeredPublish.key)
        reply(
            to: .social,
            String(
                localized:
                    "Subo primero el video. El carrusel de \(account.title) sale el \(StaggeredPublish.clockText(when)) para que no compitan."
            ))
    }

    func publishDeferredPosts(at now: Date) {
        var pending = stores.runState.seen(StaggeredPublish.key)
        guard isIdle, let id = StaggeredPublish.firstDue(pending, at: now) else { return }
        pending[id] = nil
        stores.runState.saveSeen(pending, key: StaggeredPublish.key)
        guard let account = stores.contentAccounts.find(id), stores.contentAccounts.draftText(account) != nil else {
            Log(agent: .content).write("Carrusel pendiente de \(id): no encontré el borrador, no se publica")
            return
        }
        publishOnly[account.id] = StaggeredPublish.only(.post, for: account, catalog: networks)
        runScheduled(.linkedInPublish, manual: false, account: account.id)
    }
}
