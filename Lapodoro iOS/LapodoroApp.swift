import SwiftUI
import os

@main
struct LapodoroApp_iOS: App {
    @StateObject private var stopwatchManager = StopwatchManager.shared
    @StateObject private var pomodoroManager = PomodoroManager.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(stopwatchManager)
                .environmentObject(pomodoroManager)
                .onAppear {
                    UIApplication.shared.applicationSupportsShakeToEdit = false
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        pomodoroManager.onForeground()
                    }
                }
        }
    }
}
