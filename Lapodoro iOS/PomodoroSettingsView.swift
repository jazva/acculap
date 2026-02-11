import SwiftUI

struct PomodoroSettingsView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager

    var body: some View {
        NavigationStack {
            ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                // Settings card
                VStack(spacing: 20) {
                    settingRow(label: "Work", value: "\(pomodoroManager.workDurationMinutes) min", color: workColor) {
                        Picker("", selection: $pomodoroManager.workDurationMinutes) {
                            ForEach(Array(stride(from: 5, through: 60, by: 5)), id: \.self) { m in
                                Text("\(m) min").tag(m)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Divider()

                    settingRow(label: "Move", value: "\(pomodoroManager.moveDurationMinutes) min", color: moveColor) {
                        Picker("", selection: $pomodoroManager.moveDurationMinutes) {
                            ForEach(1...15, id: \.self) { m in
                                Text("\(m) min").tag(m)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    Divider()

                    settingRow(label: "Until", value: pomodoroManager.formattedUntilTime, color: .gray) {
                        DatePicker("", selection: $pomodoroManager.untilTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.white.opacity(0.08))
                )
                .padding(.horizontal, 24)

                // Round count
                Text("\(pomodoroManager.totalRounds) round\(pomodoroManager.totalRounds == 1 ? "" : "s")")
                    .font(.system(size: 17, design: .rounded))
                    .foregroundColor(.secondary)

                Spacer()

                // Start button
                Button(action: { pomodoroManager.startSession() }) {
                    Text("START")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(red: 1.0, green: 0.27, blue: 0.23))
                        )
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            } // ZStack
            .navigationTitle("Pomodoro")
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private var workColor: Color { Color(red: 1.0, green: 0.75, blue: 0.3) }
    private var moveColor: Color { Color(red: 0.3, green: 0.8, blue: 0.7) }

    private func settingRow<Content: View>(label: String, value: String, color: Color, @ViewBuilder picker: () -> Content) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(.system(size: 17, weight: .medium))
            Spacer()
            picker()
                .tint(color)
        }
    }
}
