import AppIntents

struct ToggleTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Lapodoro Timer"
    static var description = IntentDescription("Start the timer or record a lap",
                                              categoryName: "Lapodoro",
                                              searchKeywords: ["timer", "lap", "start", "stop"])

    static var openAppWhenRun: Bool { true }

    static var parameterSummary: some ParameterSummary {
        Summary("Toggle the Lapodoro timer")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = StopwatchManager.shared

        if !manager.isInitialized {
            try await Task.sleep(for: .milliseconds(500))
        }

        if manager.isRunning {
            manager.recordLap()
        } else {
            manager.startTimer()
        }

        return .result()
    }
}
