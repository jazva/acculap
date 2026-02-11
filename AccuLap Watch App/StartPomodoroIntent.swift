import AppIntents
import SwiftUI

struct StartPomodoroIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Pomodoro Timer"
    static var description = IntentDescription("Start a pomodoro work/move cycle timer with your last-used settings",
                                              categoryName: "Lapodoro",
                                              searchKeywords: ["pomodoro", "focus", "work", "timer", "break"])

    static var openAppWhenRun: Bool { true }

    static var parameterSummary: some ParameterSummary {
        Summary("Start a pomodoro session")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = PomodoroManager.shared

        // Don't start if already active
        guard !manager.isActive else {
            return .result()
        }

        // Small delay to let the app initialize
        if !manager.hasUsedPomodoro {
            // First time — app will open and user can configure via settings sheet
            return .result()
        }

        manager.startSessionWithDefaults()
        return .result()
    }
}
