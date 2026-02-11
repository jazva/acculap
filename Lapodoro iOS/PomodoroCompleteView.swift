import SwiftUI

struct PomodoroCompleteView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager

    var body: some View {
        ZStack {
        Color.black.ignoresSafeArea()

        VStack(spacing: 24) {
            Spacer()

            // Done header
            Text("DONE")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(.green)

            // Stats
            VStack(spacing: 16) {
                statRow(icon: "checkmark.circle.fill", label: "Rounds", value: "\(pomodoroManager.completedRounds)", color: .green)

                Divider()

                statRow(icon: "briefcase.fill", label: "Work", value: "\(Int(pomodoroManager.totalWorkSeconds / 60)) min", color: Color(red: 1.0, green: 0.75, blue: 0.3))

                Divider()

                statRow(icon: "figure.walk", label: "Move", value: "\(Int(pomodoroManager.totalMoveSeconds / 60)) min", color: Color(red: 0.3, green: 0.8, blue: 0.7))

                Divider()

                statRow(icon: "flame.fill", label: "Streak", value: "\(pomodoroManager.streakCount) day\(pomodoroManager.streakCount == 1 ? "" : "s")", color: .orange)

                Divider()

                statRow(icon: "clock.fill", label: "Total today", value: "\(pomodoroManager.todayRounds) round\(pomodoroManager.todayRounds == 1 ? "" : "s")", color: .blue)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.08))
            )
            .padding(.horizontal, 24)

            Spacer()

            // OK button
            Button(action: { pomodoroManager.dismiss() }) {
                Text("OK")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.green)
                    )
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
        } // ZStack
    }

    private func statRow(icon: String, label: String, value: String, color: Color) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 24)
            Text(label)
                .font(.system(size: 17))
            Spacer()
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundColor(color)
        }
    }
}
