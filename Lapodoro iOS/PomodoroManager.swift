import Foundation
import SwiftUI
import UIKit
import UserNotifications
import os

enum PomodoroPhase: String, Codable {
    case work
    case move
}

enum PomodoroState: Equatable {
    case idle
    case running(PomodoroPhase)
    case paused(PomodoroPhase)
    case completed
}

@MainActor
class PomodoroManager: ObservableObject {
    static let shared = PomodoroManager()
    private let logger = Logger(subsystem: "com.jazva.Lapodoro", category: "PomodoroManager")
    private let defaults = UserDefaults.standard

    // MARK: - Settings

    private var isInitialized = false

    @Published var workDurationMinutes: Int = 25 {
        didSet { guard isInitialized else { return }; defaults.set(workDurationMinutes, forKey: Keys.workDuration); recalculateRounds() }
    }
    @Published var moveDurationMinutes: Int = 5 {
        didSet { guard isInitialized else { return }; defaults.set(moveDurationMinutes, forKey: Keys.moveDuration); recalculateRounds() }
    }
    @Published var untilTime: Date = Date().addingTimeInterval(3600) {
        didSet { guard isInitialized else { return }; defaults.set(untilTime.timeIntervalSince1970, forKey: Keys.untilTime); recalculateRounds() }
    }
    @Published var hasUsedPomodoro: Bool = false {
        didSet { guard isInitialized else { return }; defaults.set(hasUsedPomodoro, forKey: Keys.hasUsedPomodoro) }
    }

    // MARK: - Runtime State

    @Published var state: PomodoroState = .idle
    @Published var currentRound: Int = 0
    @Published var totalRounds: Int = 0
    @Published var remainingSeconds: TimeInterval = 0
    @Published var phaseProgress: Double = 0.0
    @Published var workEndingWarning: Bool = false

    // MARK: - Completion Stats

    @Published var completedRounds: Int = 0
    @Published var totalWorkSeconds: TimeInterval = 0
    @Published var totalMoveSeconds: TimeInterval = 0

    // MARK: - Acknowledgment

    @Published var awaitingAcknowledgment: Bool = false
    @Published var nextPhaseLabel: PomodoroPhase?
    private var hapticTimer: Timer?

    // MARK: - Internal

    private var timer: Timer?
    private var phaseStartTime: Date = Date()
    private var phaseDurationSeconds: TimeInterval = 0
    private var pausedRemainingSeconds: TimeInterval = 0
    private var originalPhaseDuration: TimeInterval = 0
    private var sessionEndTime: Date = Date()

    #if DEBUG
    var debugPhaseDurationOverride: TimeInterval?
    var debugSkipThreshold: TimeInterval?
    #endif

    // MARK: - Convenience

    var isActive: Bool {
        switch state {
        case .running, .paused: return true
        default: return false
        }
    }

    var isCompleted: Bool { state == .completed }
    var isRunning: Bool { if case .running = state { return true }; return false }
    var isPaused: Bool { if case .paused = state { return true }; return false }

    var currentPhase: PomodoroPhase? {
        switch state {
        case .running(let p), .paused(let p): return p
        default: return nil
        }
    }

    var formattedUntilTime: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: untilTime)
    }

    var streakCount: Int { defaults.integer(forKey: Keys.streakCount) }

    var todayRounds: Int {
        let savedDate = Date(timeIntervalSince1970: defaults.double(forKey: Keys.dailyDate))
        if Calendar.current.isDate(savedDate, inSameDayAs: Calendar.current.startOfDay(for: Date())) {
            return defaults.integer(forKey: Keys.dailyRounds)
        }
        return 0
    }

    // MARK: - Keys

    private enum Keys {
        static let workDuration = "pomodoro_workDuration"
        static let moveDuration = "pomodoro_moveDuration"
        static let untilTime = "pomodoro_untilTime"
        static let hasUsedPomodoro = "pomodoro_hasUsed"
        static let dailyRounds = "pomodoro_dailyRounds"
        static let dailyWorkSeconds = "pomodoro_dailyWorkSeconds"
        static let dailyMoveSeconds = "pomodoro_dailyMoveSeconds"
        static let dailyDate = "pomodoro_dailyDate"
        static let streakCount = "pomodoro_streakCount"
        static let streakLastDate = "pomodoro_streakLastDate"
    }

    // MARK: - Init

    init() {
        let savedWork = defaults.integer(forKey: Keys.workDuration)
        if savedWork > 0 { self.workDurationMinutes = savedWork }
        let savedMove = defaults.integer(forKey: Keys.moveDuration)
        if savedMove > 0 { self.moveDurationMinutes = savedMove }
        self.hasUsedPomodoro = defaults.bool(forKey: Keys.hasUsedPomodoro)

        let savedUntil = defaults.double(forKey: Keys.untilTime)
        if savedUntil > 0 {
            self.untilTime = Date(timeIntervalSince1970: savedUntil)
        } else {
            self.untilTime = PomodoroManager.defaultUntilTime()
        }

        isInitialized = true
        recalculateRounds()
        requestNotificationPermission()
    }

    private static func defaultUntilTime() -> Date {
        let calendar = Calendar.current
        let now = Date()
        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let currentMinute = components.minute ?? 0
        let roundedMinute = ((currentMinute / 30) + 1) * 30
        components.minute = 0
        components.hour = (components.hour ?? 0) + (roundedMinute / 60)
        components.minute = roundedMinute % 60
        let candidate = calendar.date(from: components) ?? now.addingTimeInterval(3600)
        if candidate.timeIntervalSince(now) < 1800 {
            return candidate.addingTimeInterval(1800)
        }
        return candidate
    }

    // MARK: - Rounds

    func recalculateRounds() {
        let now = Date()
        var effectiveUntilTime = untilTime
        if effectiveUntilTime <= now {
            effectiveUntilTime = Calendar.current.date(byAdding: .day, value: 1, to: effectiveUntilTime) ?? effectiveUntilTime
        }
        let available = effectiveUntilTime.timeIntervalSince(now)
        let roundDuration = TimeInterval((workDurationMinutes + moveDurationMinutes) * 60)
        totalRounds = roundDuration > 0 ? max(1, Int(available / roundDuration)) : 1
    }

    // MARK: - Session Control

    func startSession() {
        hasUsedPomodoro = true
        recalculateRounds()
        sessionEndTime = untilTime
        if sessionEndTime <= Date() {
            sessionEndTime = Calendar.current.date(byAdding: .day, value: 1, to: sessionEndTime) ?? sessionEndTime
        }
        currentRound = 1
        completedRounds = 0
        totalWorkSeconds = 0
        totalMoveSeconds = 0
        startPhase(.work)
        scheduleAllNotifications()
    }

    func startSessionWithDefaults() {
        recalculateRounds()
        startSession()
    }

    private func startPhase(_ phase: PomodoroPhase) {
        let durationMinutes = phase == .work ? workDurationMinutes : moveDurationMinutes
        #if DEBUG
        phaseDurationSeconds = debugPhaseDurationOverride ?? TimeInterval(durationMinutes * 60)
        #else
        phaseDurationSeconds = TimeInterval(durationMinutes * 60)
        #endif

        originalPhaseDuration = phaseDurationSeconds
        phaseStartTime = Date()
        remainingSeconds = phaseDurationSeconds
        phaseProgress = 0.0
        state = .running(phase)
        startTimer()
        playPhaseStartHaptic(phase)
    }

    func pause() {
        guard case .running(let phase) = state else { return }
        pausedRemainingSeconds = max(0, phaseDurationSeconds - Date().timeIntervalSince(phaseStartTime))
        stopTimer()
        cancelAllNotifications()
        state = .paused(phase)
    }

    func resume() {
        guard case .paused(let phase) = state else { return }
        phaseDurationSeconds = pausedRemainingSeconds
        phaseStartTime = Date()
        remainingSeconds = phaseDurationSeconds
        state = .running(phase)
        startTimer()
        scheduleAllNotifications()
    }

    func skip() {
        guard let phase = currentPhase else { return }

        // Fresh elapsed calculation from wall clock
        let segmentElapsed = Date().timeIntervalSince(phaseStartTime)
        let currentRemaining = max(0, phaseDurationSeconds - segmentElapsed)
        let totalPhaseElapsed = originalPhaseDuration - currentRemaining

        stopTimer()
        cancelAllNotifications()

        #if DEBUG
        let skipThreshold = debugSkipThreshold ?? 15.0
        #else
        let skipThreshold: TimeInterval = 15.0
        #endif

        if totalPhaseElapsed < skipThreshold {
            // Skipped too early — advance phase without counting
            switch phase {
            case .work:
                startPhase(.move)
            case .move:
                // Don't count the round, just start work for the same round
                startPhase(.work)
            }
        } else {
            creditPhaseTime(phase, seconds: totalPhaseElapsed)
            advanceToNextPhase()
        }
        if isActive { scheduleAllNotifications() }
    }

    func stop() {
        hapticTimer?.invalidate()
        hapticTimer = nil
        awaitingAcknowledgment = false
        nextPhaseLabel = nil

        if let phase = currentPhase {
            let elapsed = phaseDurationSeconds - remainingSeconds
            creditPhaseTime(phase, seconds: elapsed)
        }
        stopTimer()
        cancelAllNotifications()

        if completedRounds > 0 || totalWorkSeconds > 0 || totalMoveSeconds > 0 {
            saveDailyStats()
            state = .completed
        } else {
            state = .idle
        }
    }

    func dismiss() {
        hapticTimer?.invalidate()
        hapticTimer = nil
        awaitingAcknowledgment = false
        nextPhaseLabel = nil
        cancelAllNotifications()
        state = .idle
        currentRound = 0
        totalRounds = 0
        remainingSeconds = 0
        phaseProgress = 0
    }

    // MARK: - Advancement

    private func advanceToNextPhase() {
        guard let phase = currentPhase else { return }
        switch phase {
        case .work:
            startPhase(.move)
        case .move:
            completedRounds += 1
            if currentRound < totalRounds {
                currentRound += 1
                startPhase(.work)
            } else {
                saveDailyStats()
                playSessionCompleteHaptic()
                state = .completed
            }
        }
    }

    private func creditPhaseTime(_ phase: PomodoroPhase, seconds: TimeInterval) {
        switch phase {
        case .work: totalWorkSeconds += seconds
        case .move: totalMoveSeconds += seconds
        }
    }

    // MARK: - Timer

    private func startTimer() {
        stopTimer()
        let t = Timer(timeInterval: 1.0, target: TimerTarget { [weak self] in
            Task { @MainActor in self?.timerTick() }
        }, selector: #selector(TimerTarget.fire), userInfo: nil, repeats: true)
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func timerTick() {
        guard case .running(let phase) = state else { return }
        let elapsed = Date().timeIntervalSince(phaseStartTime)
        let prevRemaining = remainingSeconds
        remainingSeconds = max(0, phaseDurationSeconds - elapsed)
        phaseProgress = phaseDurationSeconds > 0 ? min(1.0, elapsed / phaseDurationSeconds) : 1.0

        // 30-second warning (work phase only)
        if phase == .work && remainingSeconds <= 30 && remainingSeconds > 0 {
            if !workEndingWarning { workEndingWarning = true }
            if prevRemaining > 30 {
                // Just crossed the 30-second mark — ta, tatata warning
                playRhythm([0.3, 0.15, 0.15, 0.15], style: .heavy)
            } else {
                // Periodic ta-ta nudge every 5 seconds
                for boundary in stride(from: 25, through: 5, by: -5) {
                    let b = TimeInterval(boundary)
                    if prevRemaining > b && remainingSeconds <= b {
                        playRhythm([0.25, 0.25], style: .medium)
                        break
                    }
                }
            }
        } else if workEndingWarning {
            workEndingWarning = false
        }

        if remainingSeconds <= 0 {
            workEndingWarning = false
            creditPhaseTime(phase, seconds: phaseDurationSeconds)
            stopTimer()
            beginAwaitingAcknowledgment(from: phase)
        }
    }

    private func beginAwaitingAcknowledgment(from phase: PomodoroPhase) {
        switch phase {
        case .work:
            // Work ended → await acknowledgment before starting move
            nextPhaseLabel = .move
        case .move:
            // Move ended → auto-start work immediately (no acknowledgment needed)
            advanceToNextPhase()
            if isActive { scheduleAllNotifications() }
            return
        }

        awaitingAcknowledgment = true
        phaseProgress = 1.0
        remainingSeconds = 0
        playPhaseStartHaptic(nextPhaseLabel ?? .move)

        hapticTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.awaitingAcknowledgment else { return }
                // ta, ta, tatata reminder
                self.playRhythm([0.3, 0.3, 0.15, 0.15, 0.15])
            }
        }
    }

    func acknowledge() {
        guard awaitingAcknowledgment else { return }
        hapticTimer?.invalidate()
        hapticTimer = nil
        awaitingAcknowledgment = false
        nextPhaseLabel = nil
        advanceToNextPhase()
        if isActive { scheduleAllNotifications() }
    }

    // MARK: - Foreground Recovery

    func onForeground() {
        guard !awaitingAcknowledgment else { return }
        guard case .running(let phase) = state else { return }
        let elapsed = Date().timeIntervalSince(phaseStartTime)
        if elapsed >= phaseDurationSeconds {
            creditPhaseTime(phase, seconds: phaseDurationSeconds)
            stopTimer()
            fastForwardExpiredPhases(from: phase, overflowSeconds: elapsed - phaseDurationSeconds)
        } else {
            remainingSeconds = max(0, phaseDurationSeconds - elapsed)
            phaseProgress = phaseDurationSeconds > 0 ? min(1.0, elapsed / phaseDurationSeconds) : 1.0
        }
    }

    private func fastForwardExpiredPhases(from startPhase: PomodoroPhase, overflowSeconds: TimeInterval) {
        var remaining = overflowSeconds
        var phase = startPhase

        while remaining > 0 {
            switch phase {
            case .work: phase = .move
            case .move:
                completedRounds += 1
                if currentRound >= totalRounds {
                    saveDailyStats()
                    state = .completed
                    return
                }
                currentRound += 1
                phase = .work
            }

            #if DEBUG
            let nextDuration = debugPhaseDurationOverride ?? TimeInterval((phase == .work ? workDurationMinutes : moveDurationMinutes) * 60)
            #else
            let nextDuration = TimeInterval((phase == .work ? workDurationMinutes : moveDurationMinutes) * 60)
            #endif

            if remaining >= nextDuration {
                creditPhaseTime(phase, seconds: nextDuration)
                remaining -= nextDuration
            } else {
                phaseDurationSeconds = nextDuration
                phaseStartTime = Date().addingTimeInterval(-remaining)
                remainingSeconds = nextDuration - remaining
                phaseProgress = remaining / nextDuration
                state = .running(phase)
                startTimer()
                scheduleAllNotifications()
                return
            }
        }

        switch phase {
        case .work: self.startPhase(.move)
        case .move:
            completedRounds += 1
            if currentRound >= totalRounds {
                saveDailyStats()
                playSessionCompleteHaptic()
                state = .completed
                return
            }
            currentRound += 1
            self.startPhase(.work)
        }
    }

    // MARK: - Haptics (iOS)

    /// Play a rhythmic haptic pattern from an array of delays (seconds between each beat)
    private func playRhythm(_ beats: [TimeInterval], style: UIImpactFeedbackGenerator.FeedbackStyle = .heavy) {
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.prepare()
        var offset: TimeInterval = 0
        for beat in beats {
            DispatchQueue.main.asyncAfter(deadline: .now() + offset) {
                gen.impactOccurred()
            }
            offset += beat
        }
    }

    private func playPhaseStartHaptic(_ phase: PomodoroPhase) {
        switch phase {
        case .work:
            // ta, ta, tatata, tata — "back to work" rhythm
            playRhythm([0.4, 0.4, 0.15, 0.15, 0.15, 0.3, 0.2, 0.2])
        case .move:
            // ta, ta, tatata, tatatata, tata — "get up and move" rhythm
            playRhythm([0.4, 0.4, 0.15, 0.15, 0.15, 0.12, 0.12, 0.12, 0.12, 0.3, 0.2, 0.2])
        }
    }

    private func playSessionCompleteHaptic() {
        // Celebratory: ta-ta, tatatata, ta!
        playRhythm([0.3, 0.3, 0.12, 0.12, 0.12, 0.12, 0.4, 0.0])
    }

    // MARK: - Notifications

    private static let notificationPrefix = "pomodoro_"

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func scheduleAllNotifications() {
        cancelAllNotifications()
        guard case .running(let currentPhaseValue) = state else { return }

        #if DEBUG
        let workSec = debugPhaseDurationOverride ?? TimeInterval(workDurationMinutes * 60)
        let moveSec = debugPhaseDurationOverride ?? TimeInterval(moveDurationMinutes * 60)
        #else
        let workSec = TimeInterval(workDurationMinutes * 60)
        let moveSec = TimeInterval(moveDurationMinutes * 60)
        #endif

        let currentPhaseRemaining = max(1, remainingSeconds)
        var offset: TimeInterval = currentPhaseRemaining
        var phase = currentPhaseValue
        var round = currentRound
        var index = 0

        while round <= totalRounds && index < 64 {
            let content = UNMutableNotificationContent()
            content.sound = .default

            switch phase {
            case .work:
                content.title = "Time to Move"
                content.body = "Work done — stretch & move! Round \(round)/\(totalRounds)"
                phase = .move
            case .move:
                if round >= totalRounds {
                    content.title = "Session Complete"
                    content.body = "You finished all \(totalRounds) rounds!"
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: offset, repeats: false)
                    let request = UNNotificationRequest(identifier: "\(Self.notificationPrefix)\(index)", content: content, trigger: trigger)
                    UNUserNotificationCenter.current().add(request)
                    return
                } else {
                    content.title = "Back to Work"
                    content.body = "Move break over — round \(round + 1)/\(totalRounds)"
                    round += 1
                    phase = .work
                }
            }

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: offset, repeats: false)
            let request = UNNotificationRequest(identifier: "\(Self.notificationPrefix)\(index)", content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(request)

            let nextDuration = phase == .work ? workSec : moveSec
            offset += nextDuration
            index += 1
        }
    }

    private func cancelAllNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(Self.notificationPrefix) }
            if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
        }
    }

    // MARK: - Persistence

    private func saveDailyStats() {
        let today = Calendar.current.startOfDay(for: Date())
        let savedDate = Date(timeIntervalSince1970: defaults.double(forKey: Keys.dailyDate))

        if Calendar.current.isDate(savedDate, inSameDayAs: today) {
            defaults.set(defaults.integer(forKey: Keys.dailyRounds) + completedRounds, forKey: Keys.dailyRounds)
            defaults.set(defaults.double(forKey: Keys.dailyWorkSeconds) + totalWorkSeconds, forKey: Keys.dailyWorkSeconds)
            defaults.set(defaults.double(forKey: Keys.dailyMoveSeconds) + totalMoveSeconds, forKey: Keys.dailyMoveSeconds)
        } else {
            updateStreak(lastDate: savedDate, today: today)
            defaults.set(completedRounds, forKey: Keys.dailyRounds)
            defaults.set(totalWorkSeconds, forKey: Keys.dailyWorkSeconds)
            defaults.set(totalMoveSeconds, forKey: Keys.dailyMoveSeconds)
            defaults.set(today.timeIntervalSince1970, forKey: Keys.dailyDate)
        }
    }

    private func updateStreak(lastDate: Date, today: Date) {
        let calendar = Calendar.current
        var streak = defaults.integer(forKey: Keys.streakCount)
        if calendar.isDate(lastDate, equalTo: today, toGranularity: .day) {
            // same day
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                  calendar.isDate(lastDate, equalTo: yesterday, toGranularity: .day) {
            streak += 1
        } else {
            streak = 1
        }
        defaults.set(streak, forKey: Keys.streakCount)
        defaults.set(today.timeIntervalSince1970, forKey: Keys.streakLastDate)
    }
}

// MARK: - Timer Target

private class TimerTarget: NSObject {
    let callback: () -> Void
    init(_ callback: @escaping () -> Void) { self.callback = callback }
    @objc func fire() { callback() }
}
