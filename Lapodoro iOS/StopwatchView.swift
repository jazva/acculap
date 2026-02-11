import SwiftUI

struct StopwatchView: View {
    @EnvironmentObject var stopwatchManager: StopwatchManager

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Timer display
                HStack(spacing: 0) {
                    Text(String(format: "%02d", minutes))
                    Text(":")
                    Text(String(format: "%02d", seconds))
                    Text(".")
                    Text(String(format: "%02d", hundredths))
                }
                .font(.system(size: 80, weight: .thin, design: .monospaced))
                .foregroundColor(.white)
                .padding(.top, 40)
                .padding(.bottom, 16)

                // Buttons
                HStack {
                    // Left button: Lap or Reset
                    Button(action: leftAction) {
                        Circle()
                            .fill(Color(white: 0.2))
                            .frame(width: 85, height: 85)
                            .overlay(
                                Text(leftButtonLabel)
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundColor(leftButtonEnabled ? .white : Color(white: 0.5))
                            )
                    }
                    .disabled(!leftButtonEnabled)

                    Spacer()

                    // Right button: Start/Stop
                    Button(action: toggleTimer) {
                        Circle()
                            .fill(stopwatchManager.isRunning ? Color(red: 0.35, green: 0.08, blue: 0.07) : Color(red: 0.08, green: 0.3, blue: 0.08))
                            .frame(width: 85, height: 85)
                            .overlay(
                                Text(stopwatchManager.isRunning ? "Stop" : "Start")
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundColor(stopwatchManager.isRunning ? .red : .green)
                            )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

                Divider()

                // Lap list
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(allLaps.enumerated().reversed()), id: \.element) { index, lap in
                            LapRowView(lapNumber: index + 1, lapTime: lap)
                            Divider()
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Helpers

    private var allLaps: [TimeInterval] {
        var laps = stopwatchManager.laps
        if stopwatchManager.isRunning {
            laps.append(stopwatchManager.elapsedTime - stopwatchManager.laps.reduce(0, +))
        }
        return laps
    }

    private var minutes: Int { Int(stopwatchManager.elapsedTime) / 60 }
    private var seconds: Int { Int(stopwatchManager.elapsedTime) % 60 }
    private var hundredths: Int { Int((stopwatchManager.elapsedTime.truncatingRemainder(dividingBy: 1)) * 100) }

    private var leftButtonEnabled: Bool {
        stopwatchManager.isRunning || stopwatchManager.elapsedTime > 0
    }

    private var leftButtonLabel: String {
        stopwatchManager.isRunning ? "Lap" : (stopwatchManager.elapsedTime > 0 ? "Reset" : "Lap")
    }

    private func leftAction() {
        if stopwatchManager.isRunning {
            stopwatchManager.recordLap()
        } else {
            stopwatchManager.reset()
        }
    }

    private func toggleTimer() {
        if stopwatchManager.isRunning {
            stopwatchManager.stopTimer()
        } else {
            stopwatchManager.startTimer()
        }
    }
}

// MARK: - Lap Row

struct LapRowView: View {
    let lapNumber: Int
    let lapTime: TimeInterval

    var body: some View {
        HStack {
            Text("Lap \(lapNumber)")
                .foregroundColor(timeColor)
                .font(.system(.body, design: .rounded))
            Spacer()
            Text(formatTime(lapTime))
                .foregroundColor(timeColor)
                .font(.system(size: 17, weight: .medium, design: .monospaced))
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 20)
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let m = Int(t) / 60
        let s = Int(t) % 60
        let h = Int((t.truncatingRemainder(dividingBy: 1)) * 100)
        return String(format: "%02d:%02d.%02d", m, s, h)
    }

    private var timeColor: Color {
        let minutes = Int(lapTime) / 60
        switch minutes {
        case 0: return .white
        case 1: return Color(red: 0.95, green: 0.8, blue: 0.4)
        case 2: return Color(red: 0.9, green: 0.6, blue: 0.3)
        case 3: return Color(red: 0.85, green: 0.5, blue: 0.2)
        case 4: return Color(red: 0.8, green: 0.4, blue: 0.3)
        case 5: return Color(red: 0.75, green: 0.3, blue: 0.4)
        default: return Color(red: 0.5, green: 0.2, blue: 0.7)
        }
    }
}
