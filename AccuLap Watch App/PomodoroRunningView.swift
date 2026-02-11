import SwiftUI

struct PomodoroRunningView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager
    @State private var showingSettings = false
    @State private var pulsePhase = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top row: ellipsis settings button + phase label
                    HStack {
                        Button(action: { showingSettings = true }) {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.gray)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(.leading, 4)

                        Spacer()

                        Text(phaseLabel)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(phaseColor)

                        Spacer()

                        // Balance the layout
                        Color.clear.frame(width: 30, height: 30)
                            .padding(.trailing, 12)
                    }
                    .padding(.top, 18)

                    // Countdown with rounded rect frame
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.gray.opacity(0.2), lineWidth: 3)
                            .frame(width: 140, height: 70)

                        RoundedRectangle(cornerRadius: 16)
                            .trim(from: 0, to: pomodoroManager.phaseProgress)
                            .stroke(phaseColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .frame(width: 140, height: 70)
                            .opacity(pulsePhase ? 0.35 : 1.0)
                            .scaleEffect(pulsePhase ? 1.06 : 1.0)

                        Text(formattedTime)
                            .font(.system(size: 36, weight: .medium, design: .monospaced))
                            .foregroundColor(.white)
                            .opacity(pomodoroManager.workEndingWarning ? (pulsePhase ? 0.5 : 1.0) : 1.0)
                    }
                    .padding(.top, 8)
                    .onChange(of: pomodoroManager.workEndingWarning) { _, warning in
                        if warning {
                            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                                pulsePhase = true
                            }
                        } else {
                            withAnimation(.easeOut(duration: 0.3)) {
                                pulsePhase = false
                            }
                        }
                    }

                    // Round pips
                    roundIndicator
                        .padding(.top, 10)

                    // End time
                    Text("ends \(pomodoroManager.formattedUntilTime)")
                        .font(.system(size: 12, design: .rounded))
                        .foregroundColor(.gray.opacity(0.6))
                        .padding(.top, 12)

                    Spacer(minLength: 0)
                }

                // Buttons at bottom
                VStack {
                    Spacer()

                    if pomodoroManager.isPaused {
                        pausedLabel
                    }

                    HStack {
                        Button(action: leftAction) {
                            Circle()
                                .fill(leftButtonColor)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: leftButtonIcon)
                                        .foregroundColor(.white)
                                        .font(.system(size: 20))
                                )
                        }
                        .padding(.leading, 10)
                        .buttonStyle(PlainButtonStyle())

                        Spacer()

                        Button(action: rightAction) {
                            Circle()
                                .fill(rightButtonColor)
                                .frame(width: 50, height: 50)
                                .overlay(
                                    Image(systemName: rightButtonIcon)
                                        .foregroundColor(.white)
                                        .font(.system(size: 20))
                                )
                        }
                        .padding(.trailing, 10)
                        .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.bottom, 12)
                    .background(Color.black)
                    .frame(width: geometry.size.width)
                }

                // Acknowledgment overlay
                if pomodoroManager.awaitingAcknowledgment {
                    acknowledgmentOverlay
                }
            }
        }
        .ignoresSafeArea()
        .sheet(isPresented: $showingSettings) {
            PomodoroSettingsView()
        }
    }

    // MARK: - Phase Info

    private var phaseLabel: String {
        switch pomodoroManager.currentPhase {
        case .work: return "WORK"
        case .move: return "MOVE"
        case .none: return ""
        }
    }

    private var phaseColor: Color {
        switch pomodoroManager.currentPhase {
        case .work: return Color(red: 1.0, green: 0.75, blue: 0.3)
        case .move: return Color(red: 0.3, green: 0.8, blue: 0.7)
        case .none: return .white
        }
    }

    // MARK: - Countdown

    private var formattedTime: String {
        let total = Int(pomodoroManager.remainingSeconds)
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Round Indicator

    @ViewBuilder
    private var roundIndicator: some View {
        let maxPips = 10
        let total = pomodoroManager.totalRounds
        let displayCount = min(total, maxPips)
        let filledCount: Int = {
            if total <= maxPips { return pomodoroManager.currentRound }
            guard total > 0 else { return 0 }
            return Int((Double(pomodoroManager.currentRound) / Double(total) * Double(displayCount)).rounded())
        }()
        let pipSize: CGFloat = displayCount <= 8 ? 7 : 5
        let pipSpacing: CGFloat = displayCount <= 8 ? 4 : 2
        HStack(spacing: pipSpacing) {
            ForEach(1...max(1, displayCount), id: \.self) { pip in
                Circle()
                    .fill(pip <= filledCount ? phaseColor : Color.gray.opacity(0.3))
                    .frame(width: pipSize, height: pipSize)
            }
        }
    }

    // MARK: - Acknowledgment Overlay

    private var acknowledgmentOverlay: some View {
        let nextColor = nextPhaseColor
        return Color.black.opacity(0.9)
            .ignoresSafeArea()
            .overlay(
                VStack(spacing: 16) {
                    Text(pomodoroManager.nextPhaseLabel == .work ? "WORK" : "MOVE")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundColor(nextColor)

                    Text("Tap to start")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.gray)

                    roundIndicator
                        .padding(.top, 4)
                }
            )
            .contentShape(Rectangle())
            .onTapGesture {
                pomodoroManager.acknowledge()
            }
    }

    private var nextPhaseColor: Color {
        switch pomodoroManager.nextPhaseLabel {
        case .work: return Color(red: 1.0, green: 0.75, blue: 0.3)
        case .move: return Color(red: 0.3, green: 0.8, blue: 0.7)
        case .none: return .white
        }
    }

    // MARK: - Paused Label

    private var pausedLabel: some View {
        Text("PAUSED")
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundColor(.gray)
            .padding(.bottom, 4)
    }

    // MARK: - Button Config

    private var leftButtonIcon: String {
        pomodoroManager.isPaused ? "stop.fill" : "pause.fill"
    }

    private var leftButtonColor: Color {
        pomodoroManager.isPaused ? Color.red : Color.gray
    }

    private var rightButtonIcon: String {
        pomodoroManager.isPaused ? "play.fill" : "forward.end.fill"
    }

    private var rightButtonColor: Color {
        pomodoroManager.isPaused ? Color.green : Color(red: 0.3, green: 0.8, blue: 0.7)
    }

    private func leftAction() {
        if pomodoroManager.isPaused {
            pomodoroManager.stop()
        } else {
            pomodoroManager.pause()
        }
    }

    private func rightAction() {
        if pomodoroManager.isPaused {
            pomodoroManager.resume()
        } else {
            pomodoroManager.skip()
        }
    }
}
