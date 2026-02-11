import SwiftUI

struct PomodoroSettingsView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager
    @Environment(\.dismiss) private var dismiss

    @State private var workMinutes: Int = 25
    @State private var moveMinutes: Int = 5
    @State private var untilSlots: Int = 2

    private let workOptions = stride(from: 5, through: 60, by: 5).map { $0 }
    private let moveOptions = Array(1...15)

    var body: some View {
        List {
            Section {
                Picker("Work", selection: $workMinutes) {
                    ForEach(workOptions, id: \.self) { min in
                        Text("\(min) min")
                            .foregroundColor(Color(red: 1.0, green: 0.75, blue: 0.3))
                    }
                }
                .tint(Color(red: 1.0, green: 0.75, blue: 0.3))

                Picker("Move", selection: $moveMinutes) {
                    ForEach(moveOptions, id: \.self) { min in
                        Text("\(min) min")
                            .foregroundColor(Color(red: 0.3, green: 0.8, blue: 0.7))
                    }
                }
                .tint(Color(red: 0.3, green: 0.8, blue: 0.7))

                Picker("Until", selection: $untilSlots) {
                    ForEach(1...24, id: \.self) { slot in
                        Text(untilLabel(for: slot))
                    }
                }
            }

            Section {
                Text("\(calculatedRounds) rounds")
                    .font(.system(.body, design: .rounded))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
            }

            Section {
                Button(action: startPomodoro) {
                    Text("START")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.green)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
        .navigationTitle("Pomodoro")
        .onAppear {
            workMinutes = pomodoroManager.workDurationMinutes
            moveMinutes = pomodoroManager.moveDurationMinutes
            untilSlots = currentUntilSlots()
        }
        .onChange(of: workMinutes) { _, val in pomodoroManager.workDurationMinutes = val }
        .onChange(of: moveMinutes) { _, val in pomodoroManager.moveDurationMinutes = val }
        .onChange(of: untilSlots) { _, val in pomodoroManager.untilTime = slotsToUntilTime(val) }
    }

    // MARK: - Until Time Helpers

    private func untilLabel(for slot: Int) -> String {
        let date = Date().addingTimeInterval(Double(slot) * 1800)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func currentUntilSlots() -> Int {
        let diff = pomodoroManager.untilTime.timeIntervalSince(Date())
        return max(1, min(24, Int(round(diff / 1800))))
    }

    private func slotsToUntilTime(_ slots: Int) -> Date {
        Date().addingTimeInterval(Double(slots) * 1800)
    }

    // MARK: - Round Calculation

    private var calculatedRounds: Int {
        let totalSeconds = Double(untilSlots) * 1800
        let roundSeconds = Double(workMinutes + moveMinutes) * 60
        guard roundSeconds > 0 else { return 1 }
        return max(1, Int(totalSeconds / roundSeconds))
    }

    // MARK: - Actions

    private func startPomodoro() {
        pomodoroManager.startSession()
        dismiss()
    }
}
