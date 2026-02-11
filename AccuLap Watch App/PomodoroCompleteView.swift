import SwiftUI

struct PomodoroCompleteView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Text("DONE")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                        .padding(.top, 8)

                    Text("\(pomodoroManager.completedRounds) rounds")
                        .font(.system(size: 18, weight: .medium, design: .rounded))
                        .foregroundColor(.white)

                    // Session stats
                    HStack(spacing: 16) {
                        VStack(spacing: 2) {
                            Text(formatMinutes(pomodoroManager.totalWorkSeconds))
                                .font(.system(size: 20, weight: .medium, design: .monospaced))
                                .foregroundColor(Color(red: 1.0, green: 0.75, blue: 0.3))
                            Text("work")
                                .font(.system(size: 11, design: .rounded))
                                .foregroundColor(.gray)
                        }

                        VStack(spacing: 2) {
                            Text(formatMinutes(pomodoroManager.totalMoveSeconds))
                                .font(.system(size: 20, weight: .medium, design: .monospaced))
                                .foregroundColor(Color(red: 0.3, green: 0.8, blue: 0.7))
                            Text("move")
                                .font(.system(size: 11, design: .rounded))
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.top, 4)

                    Divider()
                        .background(Color.gray.opacity(0.3))
                        .padding(.vertical, 6)

                    // Streak & daily totals
                    HStack(spacing: 20) {
                        VStack(spacing: 2) {
                            Text("\(pomodoroManager.streakCount)")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(.orange)
                            Text("day streak")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(.gray)
                        }

                        VStack(spacing: 2) {
                            Text("\(pomodoroManager.todayRounds)")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("today")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundColor(.gray)
                        }
                    }

                    // Total time today
                    Text(formatTotalTime)
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.gray)
                        .padding(.top, 4)

                    Spacer(minLength: 20)
                }
                .padding(.horizontal)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: { pomodoroManager.dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.gray)
                    }
                }
            }
        }
    }

    private func formatMinutes(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        return "\(mins)m"
    }

    private var formatTotalTime: String {
        let total = Int(pomodoroManager.totalWorkSeconds + pomodoroManager.totalMoveSeconds)
        let hrs = total / 3600
        let mins = (total % 3600) / 60
        if hrs > 0 {
            return "\(hrs)h \(mins)m total"
        }
        return "\(mins)m total"
    }
}
