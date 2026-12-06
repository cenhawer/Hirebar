import Foundation
import HirebarDomain

private let log = Log(.ai)

extension Controller {
    func runEmailBatch(_ pending: Batch, items: [BatchItem]) {
        runningBatch = pending.id
        runningMode = .prospectingSend
        runningAccount = pending.account
        runStarted = Date()
        setStatus(AgentPrompts.statusText(for: .prospectingSend, count: items.count, since: TextTools.shortTime()))
        Task { @MainActor [weak self] in
            await self?.sendEmailBatch(batchId: pending.id)
        }
    }

    func sendEmailBatch(batchId: String) async {
        let approved = stores.executionState.approvedItems(batch: batchId)
        var records: [ActionRecord] = []
        var sentAddresses: [String] = []
        var failedCount = 0
        for item in approved {
            let (record, sentAddress) = await sendEmailItem(item.proposal)
            records.append(record)
            if let sentAddress { sentAddresses.append(sentAddress) } else { failedCount += 1 }
        }
        saveEmailActionLog(ActionLog(batch: batchId, actions: records), batchId: batchId)
        finishEmailBatch(batchId: batchId, sentCount: sentAddresses.count, failedCount: failedCount)
    }

    private func sendEmailItem(_ proposal: Proposal) async -> (ActionRecord, String?) {
        guard case .email(let address) = proposal.target else {
            return (discardedRecord(for: proposal, reason: "destino-no-es-correo"), nil)
        }
        let message = EmailMessage(to: address, subject: proposal.title, body: proposal.text ?? "")
        switch await email.send(message) {
        case .sent:
            let record = ActionRecord(
                itemId: proposal.id, action: proposal.action, target: proposal.target, sentText: message.body, outcome: .done,
                at: clock.now())
            return (record, address)
        case .notConnected:
            return (discardedRecord(for: proposal, reason: "gmail-no-conectado"), nil)
        case .authExpired:
            return (discardedRecord(for: proposal, reason: "gmail-expiro"), nil)
        case .rejected(let reason):
            return (discardedRecord(for: proposal, reason: reason), nil)
        }
    }

    private func discardedRecord(for proposal: Proposal, reason: String) -> ActionRecord {
        ActionRecord(
            itemId: proposal.id, action: proposal.action, target: proposal.target, outcome: .discarded, reason: reason, at: clock.now())
    }

    private func saveEmailActionLog(_ actionLog: ActionLog, batchId: String) {
        do {
            try stores.executionState.saveActionLog(actionLog, batch: batchId)
        } catch {
            log.write("Envío de correos \(batchId): no pude guardar el registro de acciones")
        }
    }

    private func finishEmailBatch(batchId: String, sentCount: Int, failedCount: Int) {
        if var batch = stores.batches.find(id: batchId) {
            batch.status = failedCount == 0 ? .done : sentCount == 0 ? .failed : .done
            stores.batches.upsert(batch)
        }
        running = nil
        runningBatch = nil
        runningMode = nil
        runningAccount = nil
        verify(batchId, mode: .prospectingSend)
        reply(Self.emailResultText(sent: sentCount, failed: failedCount))
        advanceQueue()
    }

    static func emailResultText(sent: Int, failed: Int) -> String {
        guard failed > 0 else { return String(localized: "Envié \(sent) correo(s) desde tu Gmail.") }
        guard sent > 0 else {
            return String(localized: "No pude enviar ningún correo (\(failed) con error). Revisa tu conexión con Gmail en Ajustes.")
        }
        return String(localized: "Envié \(sent) correo(s); \(failed) no se pudieron enviar. Revisa tu conexión con Gmail en Ajustes.")
    }
}
