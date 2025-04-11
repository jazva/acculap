import AppIntents
import SwiftUI

// Define an intent for toggling the timer
struct ToggleTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle AccuLap Timer"
    static var description = IntentDescription("Start the timer",
                                              categoryName: "AccuLap Actions",
                                              searchKeywords: ["timer", "lap", "start", "stop"])
    
    // This ensures the app is launched if needed
    static var openAppWhenRun: Bool { true }
    
    // No parameters needed
    static var parameterSummary: some ParameterSummary {
        Summary("Toggle the AccuLap timer")
    }
    
    func perform() async throws -> IntentResult {
        print("ToggleTimerIntent performed")
        
        // Ensure execution on the main thread
        return await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let manager = StopwatchManager.shared
                print("StopwatchManager status: running=\(manager.isRunning), elapsed=\(manager.elapsedTime)")
                
                // If the manager isn't initialized yet, wait a moment
                if !manager.isInitialized {
                    // Short delay to allow initialization to complete
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        if manager.isRunning {
                            manager.recordLap()
                            print("Lap recorded successfully")
                            continuation.resume(returning: .success(dialog: "Lap Recorded"))
                        } else {
                            manager.startTimer()
                            print("Timer started successfully")
                            continuation.resume(returning: .success(dialog: "Timer started"))
                        }
                    }
                } else {
                    // Manager is ready, proceed immediately
                    if manager.isRunning {
                        manager.recordLap()
                        print("Lap recorded successfully")
                        continuation.resume(returning: .success(dialog: "Lap Recorded"))
                    } else {
                        manager.startTimer()
                        print("Timer started successfully")
                        continuation.resume(returning: .success(dialog: "Timer started"))
                    }
                }
            }
        }
    }
}
