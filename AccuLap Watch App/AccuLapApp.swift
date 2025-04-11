import SwiftUI
import AppIntents
import os

@main
struct AccuLapApp: App, AppShortcutsProvider {
    @StateObject private var stopwatchManager = StopwatchManager.shared
    private let logger = Logger(subsystem: "com.jazva.AccuLap", category: "Application")
    
    init() {
      logger.debug("App initialization complete")
    }
    
    static var appShortcuts: [AppShortcut] {
        Logger(subsystem: "com.jazva.AccuLap", category: "AppShortcuts").debug("Initializing app shortcuts")
        return [
            AppShortcut(
                intent: ToggleTimerIntent(),
                phrases: [
                    "Toggle \(.applicationName)",
                    "Start lap with \(.applicationName)",
                    "Record lap with \(.applicationName)"
                ],
                shortTitle: "Start AccuLap",
                systemImageName: "timer"
            )
        ]
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(stopwatchManager)
                .onAppear {
                    logger.debug("ContentView appeared")
                }
        }
    }
}
