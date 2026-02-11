import SwiftUI
import AppIntents
import os

@main
struct LapodoroApp: App, AppShortcutsProvider {
    @StateObject private var stopwatchManager = StopwatchManager.shared
    @StateObject private var pomodoroManager = PomodoroManager.shared
    @Environment(\.scenePhase) private var scenePhase
    private let logger = Logger(subsystem: "com.jazva.AccuLap", category: "Application")

    init() {
      logger.debug("App initialization complete")
    }

    static var appShortcuts: [AppShortcut] {
        return [
            AppShortcut(
                intent: ToggleTimerIntent(),
                phrases: [
                    "Toggle \(.applicationName)",
                    "Start lap with \(.applicationName)",
                    "Record lap with \(.applicationName)"
                ],
                shortTitle: "Start Lapodoro",
                systemImageName: "timer"
            ),
            AppShortcut(
                intent: StartPomodoroIntent(),
                phrases: [
                    "Start pomodoro with \(.applicationName)",
                    "Pomodoro \(.applicationName)",
                    "Focus timer with \(.applicationName)"
                ],
                shortTitle: "Start Pomodoro",
                systemImageName: "timer.circle.fill"
            )
        ]
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(stopwatchManager)
                .environmentObject(pomodoroManager)
                .onAppear {
                    logger.debug("ContentView appeared")
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        pomodoroManager.onForeground()
                    }
                }
        }
    }
}
