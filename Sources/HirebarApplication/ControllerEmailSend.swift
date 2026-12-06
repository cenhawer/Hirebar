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
            let proposal = item.proposal
            guard case .email(let address) = proposal.target else {
                records.append(
                    ActionRecord(
                        itemId: proposal.id, action: proposal.action, target: proposal.target, outcome: .discarded,
                        reason: "destino-no-es-correo", at: clock.now()))
                failedCount += 1
                continue
            }
            let message = EmailMessage(to: address, subject: proposal.title, body: proposal.text ?? "")
            let result = await email.send(message)
            switch result {
            case .sent:
                records.append(
                    ActionRecord(itemId: proposal.id, action: proposal.action, target: proposal.target, sentText: message.body, outcome: .done, at: clock.now()))
                sentAddresses.append(address)
            case .notConnected:
                records.append(
                    ActionRecord(
                        itemId: proposal.id, action: proposal.action, target: proposal.target, outcome: .discarded, reason: "gmail-no-conectado",
                        at: clock.now()))
                failedCount += 1
            case .authExpired:
                records.append(
                    ActionRecord(
                        itemId: proposal.id, action: proposal.action, target: proposal.target, outcome: .discarded, reason: "gmail-expiro",
                        at: clock.now()))
                failedCount += 1
            case .rejected(let reason):
                records.append(
                    ActionRecord(
                        itemId: proposal.id, action: proposal.action, target: proposal.target, outcome: .discarded, reason: reason,
                        at: clock.now()))
                failedCount += 1
            }
        }
        do {
            try stores.executionState.saveActionLog(ActionLog(batch: batchId, actions: records), batch: batchId)
        } catch {
            log.write("Envío de correos \(batchId): no pude guardar el registro de acciones")
        }
        if var batch = stores.batches.find(id: batchId) {
            batch.status = failedCount == 0 ? .done : sentAddresses.isEmpty ? .failed : .done
            stores.batches.upsert(batch)
        }
        running = nil
        runningBatch = nil
        runningMode = nil
        runningAccount = nil
        verify(batchId, mode: .prospectingSend)
        reply(Self.emailResultText(sent: sentAddresses.count, failed: failedCount))
        advanceQueue()
    }

    static func emailResultText(sent: Int, failed: Int) -> String {
        guard failed > 0 else { return String(localized: "Envié \(sent) correo(s) desde tu Gmail.") }
        guard sent > 0 else { return String(localized: "No pude enviar ningún correo (\(failed) con error). Revisa tu conexión con Gmail en Ajustes.") }
        return String(localized: "Envié \(sent) correo(s); \(failed) no se pudieron enviar. Revisa tu conexión con Gmail en Ajustes.")
    }
}
