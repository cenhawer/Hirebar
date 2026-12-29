import Foundation
import HirebarApplication

final class TestAIRunner: AIRunner {
    final class Run: AIRun {
        var isRunning = true
        var secondsSinceProgress: TimeInterval = 0
        var lastLine: String?
        func stop() { isRunning = false }
        func lastOutputLine() -> String? { lastLine }
    }

    var failure: AIRunFailure?
    private(set) var requests: [AIRunRequest] = []
    private(set) var runs: [Run] = []
    private(set) var completions: [@MainActor @Sendable (AIRunResult) -> Void] = []

    func start(_ request: AIRunRequest, completion: @escaping @MainActor @Sendable (AIRunResult) -> Void) -> Result<AIRun, AIRunFailure> {
        requests.append(request)
        if let failure { return .failure(failure) }
        completions.append(completion)
        let run = Run()
        runs.append(run)
        return .success(run)
    }

    func loginHint(_ kind: AIEngineKind) -> String { "" }

    private(set) var cleanedUpRunIds: [String] = []

    func cleanupBrowserTabs(runId: String) {
        cleanedUpRunIds.append(runId)
    }

    func finish(_ result: AIRunResult) {
        guard !completions.isEmpty else { return }
        completions.removeFirst()(result)
    }
}
