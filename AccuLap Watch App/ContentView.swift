import SwiftUI

struct ContentView: View {
    @EnvironmentObject var stopwatchManager: StopwatchManager
    
    var body: some View {
            GeometryReader { geometry in
                ZStack {
                    // Background
                    Color.black.edgesIgnoringSafeArea(.all)
                    
                    VStack(spacing: 0) {
                        // Time display at the top
                        HStack(spacing: 0) {
                            Text(String(format: "%02d", minutes))
                            Text(":")
                            Text(String(format: "%02d", seconds))
                            Text(".")
                            Text(String(format: "%02d", hundredths))
                        }
                        .font(.system(size: 36, weight: .medium, design: .monospaced))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 35)
                        .padding(.bottom, 0)
                        
                        // Scrollable lap list (fills remaining space)
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(allLaps.enumerated().reversed()), id: \.element) { index, lap in
                                    LapRowView(lapNumber: index + 1, lapTime: lap)
                                    if index > 0 {
                                        Divider()
                                            .background(Color.gray.opacity(0.5))
                                    }
                                }
                            }
                        }
                        .padding(.bottom, 0) // Reserve space for buttons

                        Spacer(minLength: 0)
                    }
                    
                    // Buttons positioned at bottom corners
                    VStack {
                        Spacer()
                        HStack {
                            // Left button
                            Button(action: stopwatchManager.isRunning ? recordLap : reset) {
                                Circle()
                                    .fill(Color.gray)
                                    .frame(width: 50, height: 50)
                                    .overlay(
                                        Image(systemName: stopwatchManager.isRunning ? "forward.frame" : "arrow.counterclockwise")
                                            .foregroundColor(.white)
                                            .font(.system(size: 20))
                                    )
                            }
                            .disabled(!stopwatchManager.isRunning && stopwatchManager.elapsedTime == 0)
                            .padding(.leading, 10)
                            .buttonStyle(PlainButtonStyle())
                            
                            Spacer()
                            // Version + Build Label in the middle
                                    Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0").\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")")
                                        .font(.system(size: 10))
                                        .foregroundColor(.gray.opacity(0.7))
                                    
                                    Spacer()
                            // Right button
                            Button(action: toggleTimer) {
                                Circle()
                                    .fill(stopwatchManager.isRunning ? Color.red : Color.green)
                                    .frame(width: 50, height: 50)
                                    .overlay(
                                        Image(systemName: stopwatchManager.isRunning ? "stop.fill" : "play.fill")
                                            .foregroundColor(.white)
                                            .font(.system(size: 20))
                                    )
                            }
                            .padding(.trailing, 10)
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.bottom, 12) // Space from bottom edge
                        .background(Color.black) // Ensure the button area has a solid background
                        .frame(width: geometry.size.width) // Full width for button row
                    }
                }
            }
            .edgesIgnoringSafeArea(.all) // Allow content to extend to bottom edge
        }
    
    private var allLaps: [TimeInterval] {
        var laps = stopwatchManager.laps
        if stopwatchManager.isRunning {
            laps.append(stopwatchManager.elapsedTime - stopwatchManager.laps.reduce(0, +))
        }
        return laps
    }
    
    private var minutes: Int {
        Int(stopwatchManager.elapsedTime) / 60
    }
    
    private var seconds: Int {
        Int(stopwatchManager.elapsedTime) % 60
    }
    
    private var hundredths: Int {
        Int((stopwatchManager.elapsedTime.truncatingRemainder(dividingBy: 1)) * 100)
    }
    
    private func toggleTimer() {
        if stopwatchManager.isRunning {
            stopwatchManager.stopTimer()
        } else {
            stopwatchManager.startTimer()
        }
    }
    
    private func recordLap() {
        stopwatchManager.recordLap()
    }
    
    private func reset() {
        stopwatchManager.reset()
    }
}

struct LapRowView: View {
    let lapNumber: Int
    let lapTime: TimeInterval
    
    var body: some View {
        HStack {
            Text("Lap \(lapNumber)")
                .foregroundColor(getTimeColor())
                .font(.system(.body, design: .rounded))
            Spacer()
            Text(formatTime(lapTime))
                .foregroundColor(getTimeColor())
                .font(.system(size: 16, weight: .medium, design: .monospaced))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
        .padding(.horizontal)
    }
    
    private func formatTime(_ timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        let hundredths = Int((timeInterval.truncatingRemainder(dividingBy: 1)) * 100)
        return String(format: "%02d:%02d.%02d", minutes, seconds, hundredths)
    }
    
    private func getTimeColor() -> Color {
        let minutes = Int(lapTime) / 60
        
        switch minutes {
        case 0:
            return Color.white
        case 1:
            return Color(red: 0.95, green: 0.8, blue: 0.4) // Gold
        case 2:
            return Color(red: 0.9, green: 0.6, blue: 0.3) // Orange
        case 3:
            return Color(red: 0.85, green: 0.5, blue: 0.2) // Amber
        case 4:
            return Color(red: 0.8, green: 0.4, blue: 0.3) // Coral
        case 5:
            return Color(red: 0.75, green: 0.3, blue: 0.4) // Salmon
        case 6:
            return Color(red: 0.7, green: 0.25, blue: 0.5) // Pink
        case 7:
            return Color(red: 0.6, green: 0.2, blue: 0.6) // Lavender
        case 8:
            return Color(red: 0.5, green: 0.2, blue: 0.7) // Purple
        case 9:
            return Color(red: 0.4, green: 0.2, blue: 0.8) // Violet
        case 10:
            return Color(red: 0.3, green: 0.2, blue: 0.9) // Indigo
        case 11:
            return Color(red: 0.2, green: 0.2, blue: 0.95) // Blue
        default:
            return Color(red: 0.1, green: 0.1, blue: 1.0) // Deep Blue
        }
    }
}
