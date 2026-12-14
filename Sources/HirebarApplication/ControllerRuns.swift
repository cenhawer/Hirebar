import Foundation
import HirebarDomain

private let log = Log(.ai)

extension Controller {
    static func noun(for mode: Mode) -> String {
        mode == .jobs ? "postulaciones" : mode == .followUpSend ? "seguimientos" : "propuestas"
    }

    func runNext() {
        guard running == nil, !reviewInFlight, !queue.isEmpty else { return }
        let (batch, items) = queue.removeFirst()
        if batch.mode == .linkedInDraft, let account = stores.contentAccounts.find(batch.account) {
            media.prepareSlides(for: account)
        }
        let account =
            stores.contentAccounts.find(batch.account)
            ?? (AgentKind.owner(of: batch.mode) == .content ? stores.contentAccounts.defaultAccount() : nil)
        let profile = TaskProfiles.profile(for: batch.mode, account: account)
        guard readyToLaunch(batch, profile: profile) else {
            runNext()
            return
        }
        if batch.mode == .prospectingSend {
            runEmailBatch(batch, items: items)
            return
        }
        let usesBrowser = TaskProfiles.needsBrowser(
            batch.mode, performanceCheckDue: account.map(stores.contentAccounts.needsPerformanceCheck) ?? false)
        let request = AIRunRequest(
            runId: batch.id,
            engine: ai.settings,
            prompt: prompts.prompt(for: batch, items: items, owner: stores.config.load().ownerName),
            playbook: Paths.playbook(for: batch.mode),
            profile: profile,
            browser: usesBrowser,
            allowedHosts: usesBrowser
                ? BrowserHosts.allowed(for: batch.mode, account: account, networks: networks, portals: stores.portals, items: items)
                : nil
        )
        launch(request, batch: batch, items: items)
    }

    func readyToLaunch(_ pending: Batch, profile: RunProfile) -> Bool {
        guard profile.canAct else { return true }
        var batch = pending
        if let pause = activePause(of: ExecutionApprovals.agent(of: batch.mode)) {
            batch.status = batch.mode.hasItems ? .pending : .interrupted
            stores.batches.upsert(batch)
            releaseApproval(of: batch.id)
            reply(pausedNotice(batch.mode, pause))
            return false
        }
        if simulateIfPracticing(batch) { return false }
        do {
            try executionGuard.prepareRun(batch: batch.id)
            return true
        } catch {
            batch.status = .failed
            stores.batches.upsert(batch)
            releaseApproval(of: batch.id)
            reply(
                String(
                    localized:
                        """
                        No pude limpiar el registro anterior de la lista \(batch.id), así que no la ejecuto: \
                        \(error.localizedDescription)
                        """
                ))
            return false
        }
    }

    func launch(_ request: AIRunRequest, batch pending: Batch, items: [BatchItem]) {
        var batch = pending
        let batchId = batch.id
        let mode = batch.mode
        if batch.status != .running {
            batch.status = .running
            stores.batches.upsert(batch)
        }
        let started = aiRunner.start(request) { [weak self] result in
            self?.finished(batchId, mode: mode, items: items, result: result)
        }
        guard case .success(let run) = started else {
            if case .failure(let failure) = started { explain(failure) }
            batch.status = .failed
            stores.batches.upsert(batch)
            if request.profile.canAct { releaseApproval(of: batch.id) }
            runNext()
            return
        }
        running = run
        runningBatch = batchId
        runningMode = mode
        runningAccount = batch.account
        runStarted = Date()
        setStatus(AgentPrompts.statusText(for: mode, count: items.count, since: TextTools.shortTime()))
        if mode == .freelance || mode == .jobs {
            reply(
                String(
                    localized:
                        """
                        \(ai.capitalizedName) empezó: \(items.count) \(Self.noun(for: mode)). Te aviso cuando termine \
                        (suele tardar 5–20 min).
                        """
                ))
        }
        let phase = request.profile.phase
        Log(agent: AgentKind.owner(of: mode)).write("IA: inicia lote \(batchId) con \(items.count) elemento(s), perfil \(phase)")
        clock.after(policy.corridas.maximum) { [weak self] in
            guard let self, self.runningBatch == batchId, let run = self.running, run.isRunning else { return }
            log.write("IA: lote \(batchId) superó 1 hora, se detiene")
            run.stop()
            self.aiRunner.cleanupBrowserTabs(runId: batchId)
        }
    }

    func explain(_ failure: AIRunFailure) {
        switch failure {
        case .unavailable(let message, let status):
            reply(message)
            setStatus(status)
        case .couldNotOpen(let detail):
            reply(String(localized: "No pude abrir \(ai.name): \(detail)"))
        }
    }

    func finished(_ batchId: String, mode: Mode, items: [BatchItem], result: AIRunResult) {
        running = nil
        runningBatch = nil
        runningMode = nil
        runningAccount = nil
        let code = result.code
        let output = result.output
        Log(agent: AgentKind.owner(of: mode)).write("IA: lote \(batchId) terminó con código \(code)")

        let acts = TaskProfiles.profile(for: mode, account: nil).canAct
        if acts { reportRestoredFiles(result.restoredFiles, after: batchId) }
        if BrowserAvailability.isUnavailable(output) {
            handleBrowserUnavailable(batchId, mode: mode, items: items, acts: acts)
            return
        }
        browserRetries[batchId] = nil
        if result.authFailed {
            handleAuthFailure(batchId, mode: mode, items: acts ? settleInterruptedExecution(batchId, mode: mode, items: items) : items)
        } else {
            if var batch = stores.batches.find(id: batchId) {
                batch.status = code == 0 ? .done : .failed
                batch.result = String(output.suffix(2000))
                stores.batches.upsert(batch)
            }
            let startedReview = report(batchId, mode: mode, code: code, output: output)
            if acts {
                let verification = verify(batchId, mode: mode)
                if mode == .jobs { recordAgentDiscards(batch: batchId, verification: verification) }
            }
            if mode == .linkedInPublish {
                announcePublications(batchId)
                if let account = stores.batches.find(id: batchId)?.account {
                    publishOnly[account] = nil
                }
            }
            guard !startedReview else { return }
        }
        advanceQueue()
    }

    func handleBrowserUnavailable(_ batchId: String, mode: Mode, items: [BatchItem], acts: Bool) {
        let attempts = (browserRetries[batchId] ?? 0) + 1
        browserRetries[batchId] = attempts
        let maxAttempts = max(policy.corridas.reintentosNavegador, 1)
        if var batch = stores.batches.find(id: batchId) {
            batch.status = .pending
            stores.batches.upsert(batch)
        }
        Log(agent: AgentKind.owner(of: mode)).write(
            "IA: lote \(batchId) no pudo usar Chrome (intento \(attempts) de \(maxAttempts))")
        guard attempts < maxAttempts else {
            browserRetries[batchId] = nil
            if acts { releaseApproval(of: batchId) }
            reply(
                String(
                    localized:
                        """
                        ⚠️ \(ai.capitalizedName) no pudo conectar con Chrome en \(attempts) intentos seguidos del lote \(batchId). \
                        Dejé de reintentar: revisa la extensión Claude in Chrome y responde "si" cuando quede lista.
                        """
                ))
            advanceQueue()
            return
        }
        let minutes = max(Int(policy.corridas.browserRetryDelay / 60), 1)
        reply(
            String(
                localized:
                    """
                    ⚠️ \(ai.capitalizedName) no pudo conectar con Chrome en el lote \(batchId) (intento \(attempts) de \(maxAttempts)). \
                    Reintento en \(minutes) min.
                    """
            ))
        clock.after(policy.corridas.browserRetryDelay) { [weak self] in
            guard let self else { return }
            guard let batch = self.stores.batches.find(id: batchId), batch.status == .pending else {
                self.browserRetries[batchId] = nil
                let status = self.stores.batches.find(id: batchId)?.status
                if acts, status != .running, status != .done {
                    self.releaseApproval(of: batchId)
                }
                log.write("IA: no reintento el lote \(batchId) porque ya no existe o se descartó")
                return
            }
            self.queue.insert((batch, items), at: 0)
            self.runNext()
        }
        advanceQueue()
    }

    func advanceQueue() {
        setStatus(queue.isEmpty ? String(localized: "en espera") : String(localized: "siguiente lista…"))
        runNext()
    }

    @discardableResult
    func verify(_ batchId: String, mode: Mode) -> ExecutionVerification? {
        let agent = ExecutionApprovals.agent(of: mode)
        let verification: ExecutionVerification?
        do {
            verification = try executionGuard.verify(batch: batchId, agent: agent)
        } catch ExecutionGuardFailure.pauseNotSaved(let pause, let found) {
            unsavedPauses[agent] = pause
            log.write("Verificación: no pude guardar la pausa de \(agent.rawValue); queda en pausa mientras la app siga abierta")
            verification = found
        } catch ExecutionGuardFailure.verificationNotSaved(let found) {
            log.write("Verificación: no pude guardar la verificación de \(batchId); su cupo queda reservado")
            verification = found
        } catch {
            log.write("Verificación: \(batchId) falló: \(error.localizedDescription)")
            verification = nil
        }
        if let verification, let batch = stores.batches.find(id: batchId) {
            if mode == .jobs {
                let found = PostulaTu.detect(from: verification, items: batch.items, at: clock.now())
                stores.postulaTu.add(found)
            }
            if mode == .jobs || mode == .freelance {
                for verdict in verification.verdicts {
                    guard let record = verdict.record, record.outcome == .done,
                        let item = batch.items.first(where: { $0.id == record.itemId })
                    else { continue }
                    stores.dailySummary.recordSent(
                        mode: mode, platform: item.platform, batch: batchId, itemId: item.id, at: clock.now())
                }
            }
        }
        return verification
    }

    func reportRestoredFiles(_ restored: [String], after batchId: String) {
        guard !restored.isEmpty else { return }
        log.write("Ejecución \(batchId): restauré archivos protegidos que cambió la IA (\(restored.joined(separator: ", ")))")
        reply(
            String(
                localized:
                    """
                    \(ai.capitalizedName) cambió archivos que no debía tocar (\(restored.joined(separator: ", "))); \
                    los dejé como estaban.
                    """
            ))
    }
}
