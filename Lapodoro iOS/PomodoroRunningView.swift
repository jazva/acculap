import SwiftUI

struct PomodoroRunningView: View {
    @EnvironmentObject var pomodoroManager: PomodoroManager
    @State private var pulsePhase = false

    private let ringSize: CGFloat = 280

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Subtle ambient glow behind ring
            Circle()
                .fill(
                    RadialGradient(
                        colors: [phaseColor.opacity(0.12), .clear],
                        center: .center,
                        startRadius: 40,
                        endRadius: 200
                    )
                )
                .frame(width: 400, height: 400)
                .blur(radius: 30)
                .offset(y: -40)

            VStack(spacing: 0) {
                Spacer()

                // Phase label
                Text(phaseLabel)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(phaseColor)
                    .tracking(4)
                    .padding(.bottom, 24)

                // Circular progress ring with countdown
                ZStack {
                    // Track
                    Circle()
                        .stroke(Color.gray.opacity(0.12), lineWidth: 6)
                        .frame(width: ringSize, height: ringSize)

                    // Progress arc
                    Circle()
                        .trim(from: 0, to: pomodoroManager.phaseProgress)
                        .stroke(phaseColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: ringSize, height: ringSize)
                        .rotationEffect(.degrees(-90))
                        .opacity(pulsePhase ? 0.35 : 1.0)
                        .scaleEffect(pulsePhase ? 1.04 : 1.0)

                    // Countdown
                    VStack(spacing: 6) {
                        Text(formattedTime)
                            .font(.system(size: 72, weight: .thin, design: .monospaced))
                            .foregroundColor(.white)
                            .opacity(pomodoroManager.workEndingWarning ? (pulsePhase ? 0.5 : 1.0) : 1.0)

                        // Round info inside ring
                        Text("round \(pomodoroManager.currentRound) of \(pomodoroManager.totalRounds)")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundColor(Color(white: 0.45))
                    }
                }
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
                .padding(.bottom, 20)

                // Round pips
                roundIndicator
                    .padding(.bottom, 8)

                // End time
                Text("ends \(pomodoroManager.formattedUntilTime)")
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(Color(white: 0.35))

                Spacer()

                // PAUSED label — always in layout, invisible when not paused
                Text("PAUSED")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.secondary)
                    .opacity(pomodoroManager.isPaused ? 1 : 0)
                    .padding(.bottom, 8)

                // Buttons — Apple style: circles at edges
                HStack {
                    Button(action: leftAction) {
                        Circle()
                            .fill(leftButtonFill)
                            .frame(width: 85, height: 85)
                            .overlay(
                                Text(leftButtonLabel)
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundColor(leftButtonTextColor)
                            )
                    }

                    Spacer()

                    Button(action: rightAction) {
                        Circle()
                            .fill(rightButtonFill)
                            .frame(width: 85, height: 85)
                            .overlay(
                                Text(rightButtonLabel)
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundColor(rightButtonTextColor)
                            )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 36)
            }

            // Acknowledgment overlay
            if pomodoroManager.awaitingAcknowledgment {
                acknowledgmentOverlay
            }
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
        case .none: return .primary
        }
    }

    private var formattedTime: String {
        let total = Int(pomodoroManager.remainingSeconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    // MARK: - Round Indicator

    @ViewBuilder
    private var roundIndicator: some View {
        let maxPips = 16
        let total = pomodoroManager.totalRounds
        let displayCount = min(total, maxPips)
        let filledCount: Int = {
            if total <= maxPips { return pomodoroManager.currentRound }
            guard total > 0 else { return 0 }
            return Int((Double(pomodoroManager.currentRound) / Double(total) * Double(displayCount)).rounded())
        }()
        let pipSize: CGFloat = displayCount <= 12 ? 8 : 6
        let pipSpacing: CGFloat = displayCount <= 12 ? 5 : 3
        HStack(spacing: pipSpacing) {
            ForEach(1...max(1, displayCount), id: \.self) { pip in
                Circle()
                    .fill(pip <= filledCount ? phaseColor : Color.gray.opacity(0.2))
                    .frame(width: pipSize, height: pipSize)
            }
        }
    }

    // MARK: - Acknowledgment

    private var acknowledgmentOverlay: some View {
        let nextColor: Color = {
            switch pomodoroManager.nextPhaseLabel {
            case .work: return Color(red: 1.0, green: 0.75, blue: 0.3)
            case .move: return Color(red: 0.3, green: 0.8, blue: 0.7)
            case .none: return .primary
            }
        }()

        return ZStack {
            Color.black.opacity(0.9)
                .ignoresSafeArea()

            // Glow behind text
            Circle()
                .fill(
                    RadialGradient(
                        colors: [nextColor.opacity(0.15), .clear],
                        center: .center,
                        startRadius: 20,
                        endRadius: 160
                    )
                )
                .frame(width: 320, height: 320)
                .blur(radius: 20)

            VStack(spacing: 20) {
                Text(pomodoroManager.nextPhaseLabel == .work ? "WORK" : "MOVE")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundColor(nextColor)

                Text("Tap to start")
                    .font(.system(size: 17, design: .rounded))
                    .foregroundColor(Color(white: 0.45))

                roundIndicator
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            pomodoroManager.acknowledge()
        }
    }

    // MARK: - Button Config

    private var leftButtonLabel: String {
        pomodoroManager.isPaused ? "Stop" : "Pause"
    }

    private var leftButtonFill: Color {
        pomodoroManager.isPaused ? Color(red: 0.35, green: 0.08, blue: 0.07) : Color(white: 0.2)
    }

    private var leftButtonTextColor: Color {
        pomodoroManager.isPaused ? .red : .white
    }

    private var rightButtonLabel: String {
        pomodoroManager.isPaused ? "Resume" : "Skip"
    }

    private var rightButtonFill: Color {
        pomodoroManager.isPaused ? Color(red: 0.08, green: 0.3, blue: 0.08) : Color(red: 0.1, green: 0.25, blue: 0.25)
    }

    private var rightButtonTextColor: Color {
        pomodoroManager.isPaused ? .green : Color(red: 0.3, green: 0.8, blue: 0.7)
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
