import SwiftUI

struct PomodoroTab: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager

    var body: some View {
        Group {
            if pomodoroManager.isCompleted {
                PomodoroCompleteView()
            } else if pomodoroManager.isActive || pomodoroManager.awaitingAcknowledgment {
                PomodoroRunningView()
            } else {
                PomodoroSettingsView()
            }
        }
    }
}
