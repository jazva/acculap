import AppIntents
import SwiftUI

struct ToggleTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle AccuLap Timer"
    static var description = IntentDescription("Start the timer or record a lap",
                                               categoryName: "AccuLap Actions",
                                               searchKeywords: ["timer", "lap", "start", "stop"])
    
    // This ensures the app is launched if needed
    static var openAppWhenRun: Bool { true }
    
    // No parameters needed
    static var parameterSummary: some ParameterSummary {
        Summary("Toggle the AccuLap timer")
    }
    
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        print("ToggleTimerIntent performed")
        
        let manager = StopwatchManager.shared
        print("StopwatchManager status: running=\(manager.isRunning), elapsed=\(manager.elapsedTime)")
        
        if !manager.isInitialized {
            print("Manager not initialized, initializing now")
            // Wait briefly for initialization
            try await Task.sleep(for: .milliseconds(500))
        }
        
        if manager.isRunning {
            manager.recordLap()
            print("Lap recorded successfully")
            return .result(dialog: "Lap Recorded")
        } else {
            manager.startTimer()
            print("Timer started successfully")
            return .result(dialog: "Timer Started")
        }
    }
}
