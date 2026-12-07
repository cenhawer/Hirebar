import Foundation
import HirebarDomain

private let log = Log(.portals)

public final class JobRadar: Radar {
    public weak var controller: Controller?

    let stores: Repositories
    let portals: PortalAccess

    let limits: EnginePolicy.JobRadar

    public init(stores: Repositories, clock: Clock, portals: PortalAccess, policy: EnginePolicy) {
        self.stores = stores
        self.portals = portals
        self.limits = policy.radares.empleo
        super.init(
            firstDelay: limits.firstDelay, seenKey: "jobradar.seen", seenWindow: limits.seenWindow, radars: policy.radares,
            runState: stores.runState, clock: clock)
    }

    override var intervalMinutes: Int { stores.agents.load(.jobs).searchEveryMinutes ?? stores.config.load().jobMinutes }

    public override func checkNow() {
        let config = stores.config.load()
        guard config.jobsOn, stores.agents.load(.jobs).enabled else {
            setStatus(String(localized: "apagado"))
            return
        }
        guard beginCheck() else { return }
        let skip = Set(seen().keys)
        let profile = stores.profile.effectiveSearch()
        let active = portals.jobs.filter { config.isEnabled($0.id) }
        let shadow = shadowState(at: clock.now())
        Task {
            var found: [Hit] = []
            var titleBlocked = 0
            for source in active {
                let result = await source.search(skip: skip, profile: profile)
                found += result.hits
                titleBlocked += result.titleBlocked
            }
            let refined = await Self.refine(
                found, profile: profile.jobs, portals: self.portals, reviewed: self.limits.revisadasPorBusqueda, mode: shadow.mode)
            await MainActor.run {
                self.record(refined, titleBlocked: titleBlocked)
                self.finish(refined.kept, examined: refined.examined)
            }
        }
    }

    func shadowState(at date: Date) -> ShadowState {
        if let state = stores.shadow.load() { return state }
        let state = ShadowState(startedAt: date)
        do {
            try stores.shadow.save(state)
            log.write("Empleo: modo sombra iniciado")
        } catch {
            log.write("Empleo: no pude guardar sombra.json: \(error.localizedDescription)")
        }
        return state
    }

    func record(_ refined: Refined, titleBlocked: Int) {
        stores.metrics.bump(.jobs, JobRule.e5.metricKey, titleBlocked)
        for (rule, count) in refined.ruleRejections { stores.metrics.bump(.jobs, rule.metricKey, count) }
        guard var state = stores.shadow.load(), state.isShadow, !refined.comparisons.isEmpty else { return }
        state.record(refined.comparisons, at: clock.now())
        do {
            try stores.shadow.save(state)
        } catch {
            log.write("Empleo: no pude guardar sombra.json: \(error.localizedDescription)")
        }
    }

    struct Refined {
        var kept: [Hit] = []
        var examined: [Hit] = []
        var comparisons: [ShadowComparison] = []
        var ruleRejections: [JobRule: Int] = [:]
    }

    static func refine(
        _ hits: [Hit], profile: JobProfile, portals: PortalAccess, reviewed: Int, mode: ShadowMode = .active
    ) async -> Refined {
        var unique: [String: Hit] = [:]
        for hit in hits where unique[hit.id] == nil { unique[hit.id] = hit }
        let examined = Array(unique.values.sorted(by: Hit.ranked).prefix(reviewed))
        var refined = Refined(examined: examined)
        let context = Context(mode: mode, profile: profile)
        for hit in examined {
            guard let source = portals.jobs.first(where: { $0.owns(hit) }) else { continue }
            if let listing = JobRules.listing(hit.facts, profile: profile) {
                let described = Described(text: hit.title, location: hit.facts?.location ?? "")
                keepIfNeeded(hit, described: described, new: listing, context: context, upgrade: false, into: &refined)
                continue
            }
            if let body = hit.facts?.description {
                decide(hit, described: Described(text: body, location: hit.facts?.location ?? ""), context: context, into: &refined)
                continue
            }
            guard case .read(let address) = source.descriptionCheck(for: hit) else {
                let titleVerdict = JobRules.title(hit.title, company: hit.facts?.company ?? "", profile: profile)
                let described = Described(text: hit.title, location: "")
                keepIfNeeded(hit, described: described, new: titleVerdict, context: context, upgrade: false, into: &refined)
                continue
            }
            guard let page = await portals.fetcher.text(address), let text = source.descriptionText(from: page) else {
                await portals.fetcher.pause(1)
                continue
            }
            if let reason = source.staleReason(page: page, profile: profile) {
                log.write("Empleo: descartada \(hit.platform) · \(hit.title): \(reason)")
                await portals.fetcher.pause(1)
                continue
            }
            let location = source.location(from: page)
            decide(hit, described: Described(text: text, location: location), context: context, into: &refined)
            await portals.fetcher.pause(1.2)
        }
        return refined
    }

    struct Context {
        let mode: ShadowMode
        let profile: JobProfile
    }

    struct Described {
        let text: String
        let location: String
    }

    private static func decide(_ hit: Hit, described: Described, context: Context, into refined: inout Refined) {
        var facts = hit.facts ?? OfferFacts()
        facts.location = described.location
        let verdict = JobRules.evaluate(JobOffer(title: hit.title, description: described.text, facts: facts), profile: context.profile)
        keepIfNeeded(hit, described: described, new: verdict, context: context, into: &refined)
    }

    private static func keepIfNeeded(
        _ hit: Hit, described: Described, new: RuleVerdict, context: Context, upgrade: Bool = true, into refined: inout Refined
    ) {
        settle(hit, new: new, context: context, into: &refined)
        let legacy = hit.facts?.legacyBlock
        let keeps = context.mode == .shadow ? legacy == nil : new.passes
        guard keeps else {
            if context.mode == .active, case .fail(let rule, let reason) = new {
                log.write("Empleo: descartada \(hit.platform) · \(hit.title): \(rule.rawValue) \(reason)")
            }
            return
        }
        if context.mode == .active, upgrade, case .pass(let fit) = new {
            let final: Fit = (hit.fit == .stretch || fit == .stretch) ? .stretch : .strong
            let reviewed = hit.with(fit: final, detail: hit.detail + String(localized: " · descripción revisada"))
            refined.kept.append(scored(reviewed, text: described.text, location: described.location, profile: context.profile))
        } else {
            let titleOnly = described.text == hit.title
            let found = scored(
                hit, text: described.text, location: described.location, profile: context.profile, titleOnly: titleOnly)
            refined.kept.append(found)
        }
    }

    private static func settle(_ hit: Hit, new: RuleVerdict, context: Context, into refined: inout Refined) {
        if case .fail(let rule, _) = new { refined.ruleRejections[rule, default: 0] += 1 }
        guard context.mode == .shadow else { return }
        let legacy = hit.facts?.legacyBlock
        let current: RuleVerdictSummary = legacy.map(RuleVerdictSummary.fail) ?? .pass
        refined.comparisons.append(
            ShadowComparison(hit: ShadowHit(id: hit.id, title: hit.title, url: hit.url, portal: hit.platform), current: current, new: new))
    }

    static func scored(_ hit: Hit, text: String, location: String, profile: JobProfile, titleOnly: Bool = false) -> Hit {
        let breakdown = JobScreener.score(text, location: location, profile: profile)
        var detail = hit.detail + "\n" + breakdown.lines.joined(separator: " · ")
        if titleOnly { detail += String(localized: " (estimado solo con el título)") }
        return hit.with(detail: detail, fitScore: breakdown.total)
    }

    private func finish(_ found: [Hit], examined: [Hit]) {
        checking = false
        var unique: [String: Hit] = [:]
        for hit in found where unique[hit.id] == nil { unique[hit.id] = hit }
        let sorted = unique.values.sorted(by: Hit.ranked)
        let fits = sorted.filter { $0.fit == .strong }
        let hits = fits.isEmpty ? Array(sorted.prefix(limits.retoPorLista)) : Array(fits.prefix(limits.fuertesPorLista))
        remember(examined)

        let hour = TextTools.shortTime()
        guard !hits.isEmpty else {
            setStatus(String(localized: "\(hour), nada nuevo"))
            log.write("Empleo: nada nuevo")
            return
        }
        setStatus(String(localized: "\(hour), \(hits.count) avisada(s)"))
        stores.metrics.bump(.jobs, "avisados", hits.count)
        stores.metrics.bump(.jobs, "avisados_reto", hits.filter { $0.fit == .stretch }.count)
        log.write("Empleo: \(hits.count) vacante(s) avisada(s)")
        let batch = Batch(mode: .jobs, items: hits.map(BatchItem.init), status: .pending)
        stores.batches.upsert(batch)
        let title =
            fits.isEmpty
            ? String(localized: "Radar empleo: nada de tu fuerte esta hora, pero hay \(hits.count) vacante(s) RETO")
            : String(localized: "Radar empleo: \(hits.count) vacante(s) para ti")
        let auto = stores.agents.load(.jobs).autoApprove
        let ai = controller?.ai ?? AI(settings: stores.config.load().aiEngine)
        let automatic = String(localized: "\(ai.capitalizedName) ya está revisando cada vacante y postulándote; te aviso al terminar.")
        let manual =
            String(localized: "Responde \"si\" y \(ai.name) revisa cada vacante, llena el formulario y te postula. ")
            + String(localized: "\"si 1 3\" para elegir, \"no\" para descartar.")
        controller?.notifier.announce(
            batch, title: auto ? title + String(localized: " (postulación automática)") : title, footer: auto ? automatic : manual)
        if auto {
            Task { [weak self] in self?.controller?.autoApprove(self?.stores.batches.find(id: batch.id) ?? batch) }
        }
    }
}
