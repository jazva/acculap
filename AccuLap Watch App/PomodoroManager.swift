import Foundation
import SwiftUI
import WatchKit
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
    private let logger = Logger(subsystem: "com.jazva.AccuLap", category: "PomodoroManager")
    private let defaults = UserDefaults.standard

    // MARK: - Settings (UserDefaults-backed)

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

    // MARK: - Phase Transition Acknowledgment

    @Published var awaitingAcknowledgment: Bool = false
    @Published var nextPhaseLabel: PomodoroPhase?
    private var hapticTimer: Timer?

    // MARK: - Internal

    private var timer: Timer?
    private var phaseStartTime: Date = Date()
    private var phaseDurationSeconds: TimeInterval = 0
    private var pausedRemainingSeconds: TimeInterval = 0
    private var originalPhaseDuration: TimeInterval = 0
    private var extendedSession: WKExtendedRuntimeSession?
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

    var isCompleted: Bool {
        state == .completed
    }

    var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    var isPaused: Bool {
        if case .paused = state { return true }
        return false
    }

    var currentPhase: PomodoroPhase? {
        switch state {
        case .running(let phase), .paused(let phase): return phase
        default: return nil
        }
    }

    var formattedUntilTime: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: untilTime)
    }

    var streakCount: Int {
        defaults.integer(forKey: Keys.streakCount)
    }

    var todayRounds: Int {
        let savedDateInterval = defaults.double(forKey: Keys.dailyDate)
        let savedDate = Date(timeIntervalSince1970: savedDateInterval)
        let today = Calendar.current.startOfDay(for: Date())
        if Calendar.current.isDate(savedDate, inSameDayAs: today) {
            return defaults.integer(forKey: Keys.dailyRounds)
        }
        return 0
    }

    // MARK: - UserDefaults Keys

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
        logger.debug("PomodoroManager initialized: work=\(self.workDurationMinutes)m, move=\(self.moveDurationMinutes)m")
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
        // Default to at least 1 hour from now
        let candidate = calendar.date(from: components) ?? now.addingTimeInterval(3600)
        if candidate.timeIntervalSince(now) < 1800 {
            return candidate.addingTimeInterval(1800)
        }
        return candidate
    }

    // MARK: - Round Calculation

    func recalculateRounds() {
        let now = Date()
        var effectiveUntilTime = untilTime

        // If untilTime is in the past, push it to tomorrow
        if effectiveUntilTime <= now {
            effectiveUntilTime = Calendar.current.date(byAdding: .day, value: 1, to: effectiveUntilTime) ?? effectiveUntilTime
        }

        let availableSeconds = effectiveUntilTime.timeIntervalSince(now)
        let roundDuration = TimeInterval((workDurationMinutes + moveDurationMinutes) * 60)

        if roundDuration > 0 {
            totalRounds = max(1, Int(availableSeconds / roundDuration))
        } else {
            totalRounds = 1
        }
    }

    // MARK: - Session Control

    func startSession() {
        logger.debug("Starting pomodoro session: \(self.totalRounds) rounds")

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

        startExtendedSession()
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
        if let override = debugPhaseDurationOverride {
            phaseDurationSeconds = override
        } else {
            phaseDurationSeconds = TimeInterval(durationMinutes * 60)
        }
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
        if phase == .work { schedule30SecondWarning() }

        logger.debug("Phase started: \(phase.rawValue), duration: \(self.phaseDurationSeconds)s, round \(self.currentRound)/\(self.totalRounds)")
    }

    func pause() {
        guard case .running(let phase) = state else { return }
        logger.debug("Pausing pomodoro")

        pausedRemainingSeconds = max(0, phaseDurationSeconds - Date().timeIntervalSince(phaseStartTime))
        stopTimer()
        cancelAllNotifications()
        state = .paused(phase)
    }

    func resume() {
        guard case .paused(let phase) = state else { return }
        logger.debug("Resuming pomodoro")

        phaseDurationSeconds = pausedRemainingSeconds
        phaseStartTime = Date()
        remainingSeconds = phaseDurationSeconds
        state = .running(phase)

        startTimer()
        scheduleAllNotifications()
        if phase == .work { schedule30SecondWarning() }
    }

    func skip() {
        guard let phase = currentPhase else { return }
        logger.debug("Skipping phase: \(phase.rawValue)")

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
        if isActive {
            scheduleAllNotifications()
        }
    }

    func stop() {
        logger.debug("Stopping pomodoro session")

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
        endExtendedSession()

        if completedRounds > 0 || totalWorkSeconds > 0 || totalMoveSeconds > 0 {
            saveDailyStats()
            state = .completed
        } else {
            state = .idle
        }
    }

    func dismiss() {
        logger.debug("Dismissing pomodoro")
        hapticTimer?.invalidate()
        hapticTimer = nil
        awaitingAcknowledgment = false
        nextPhaseLabel = nil
        cancelAllNotifications()
        endExtendedSession()
        state = .idle
        currentRound = 0
        totalRounds = 0
        remainingSeconds = 0
        phaseProgress = 0
    }

    // MARK: - Phase Advancement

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
                // Session complete
                endExtendedSession()
                saveDailyStats()
                playSessionCompleteHaptic()
                state = .completed
                logger.debug("Pomodoro session completed: \(self.completedRounds) rounds")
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
                playRhythm([0.3, 0.15, 0.15, 0.15], type: .directionUp)
            } else {
                // Periodic ta-ta nudge every 5 seconds
                for boundary in stride(from: 25, through: 5, by: -5) {
                    let b = TimeInterval(boundary)
                    if prevRemaining > b && remainingSeconds <= b {
                        playRhythm([0.25, 0.25], type: .directionUp)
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

        // Start repeating rhythmic buzz every 3 seconds
        playPhaseStartHaptic(nextPhaseLabel ?? .move)
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.awaitingAcknowledgment else { return }
                // ta, ta, tatata reminder
                self.playRhythm([0.3, 0.3, 0.15, 0.15, 0.15])
            }
        }

        logger.debug("Awaiting acknowledgment: next phase = \(self.nextPhaseLabel?.rawValue ?? "complete")")
    }

    func acknowledge() {
        guard awaitingAcknowledgment else { return }
        logger.debug("Phase transition acknowledged")

        hapticTimer?.invalidate()
        hapticTimer = nil
        awaitingAcknowledgment = false
        nextPhaseLabel = nil

        advanceToNextPhase()
        if isActive {
            scheduleAllNotifications()
        }
    }

    // MARK: - Foreground Recovery

    func onForeground() {
        guard !awaitingAcknowledgment else { return }
        guard case .running(let phase) = state else { return }
        logger.debug("Foreground recovery: phase=\(phase.rawValue)")

        let elapsed = Date().timeIntervalSince(phaseStartTime)

        if elapsed >= phaseDurationSeconds {
            // Phase expired while backgrounded — fast-forward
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
            // Determine next phase
            switch phase {
            case .work:
                phase = .move
            case .move:
                completedRounds += 1
                if currentRound >= totalRounds {
                    endExtendedSession()
                    saveDailyStats()
                    state = .completed
                    logger.debug("Session completed during background fast-forward")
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
                // Partially into this phase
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

        // Exactly at a boundary — advance from the last credited phase
        switch phase {
        case .work:
            self.startPhase(.move)
        case .move:
            completedRounds += 1
            if currentRound >= totalRounds {
                endExtendedSession()
                saveDailyStats()
                playSessionCompleteHaptic()
                state = .completed
                logger.debug("Session completed during background fast-forward (exact boundary)")
                return
            }
            currentRound += 1
            self.startPhase(.work)
        }
    }

    // MARK: - Haptics

    /// Play a rhythmic haptic pattern from an array of delays (seconds between each beat)
    private func playRhythm(_ beats: [TimeInterval], type: WKHapticType = .notification) {
        let device = WKInterfaceDevice.current()
        var offset: TimeInterval = 0
        for beat in beats {
            DispatchQueue.main.asyncAfter(deadline: .now() + offset) {
                device.play(type)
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
        playRhythm([0.3, 0.3, 0.12, 0.12, 0.12, 0.12, 0.4, 0.0], type: .success)
    }

    // MARK: - Notifications

    private static let notificationPrefix = "pomodoro_"
    private static let warningNotificationId = "pomodoro_30s_warning"

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .providesAppNotificationSettings]) { granted, error in
            if let error = error {
                self.logger.error("Notification permission error: \(error.localizedDescription)")
            }
        }
    }

    /// Schedule notifications for ALL remaining phase transitions from the current state forward.
    /// This ensures background notifications fire even if the app is fully suspended.
    func scheduleAllNotifications() {
        cancelAllNotifications()

        guard case .running(let currentPhaseValue) = state else { return }

        let workSec: TimeInterval
        let moveSec: TimeInterval
        #if DEBUG
        workSec = debugPhaseDurationOverride ?? TimeInterval(workDurationMinutes * 60)
        moveSec = debugPhaseDurationOverride ?? TimeInterval(moveDurationMinutes * 60)
        #else
        workSec = TimeInterval(workDurationMinutes * 60)
        moveSec = TimeInterval(moveDurationMinutes * 60)
        #endif

        // Time until current phase ends
        let currentPhaseRemaining = max(1, remainingSeconds)
        var offset: TimeInterval = currentPhaseRemaining

        var phase = currentPhaseValue
        var round = currentRound
        var index = 0

        // Walk through all remaining phases and schedule a notification for each
        while round <= totalRounds && index < 64 {
            let content = UNMutableNotificationContent()
            content.sound = .default

            switch phase {
            case .work:
                content.title = "Time to Move"
                content.body = "Work done — stretch & move! Round \(round)/\(totalRounds)"
                // Next phase is move
                phase = .move
            case .move:
                if round >= totalRounds {
                    content.title = "Session Complete"
                    content.body = "You finished all \(totalRounds) rounds!"
                    // Schedule this final one and stop
                    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: offset, repeats: false)
                    let request = UNNotificationRequest(identifier: "\(Self.notificationPrefix)\(index)", content: content, trigger: trigger)
                    UNUserNotificationCenter.current().add(request)
                    logger.debug("Scheduled final notification at +\(offset)s")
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

            // Add next phase duration to offset
            let nextDuration = phase == .work ? workSec : moveSec
            offset += nextDuration
            index += 1
        }

        logger.debug("Scheduled \(index) phase notifications")
    }

    private func schedule30SecondWarning() {
        cancel30SecondWarning()
        guard case .running(.work) = state else { return }
        let fireIn = remainingSeconds - 30
        guard fireIn > 1 else { return }

        let content = UNMutableNotificationContent()
        content.title = "30 Seconds"
        content.body = "Move break coming up!"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fireIn, repeats: false)
        let request = UNNotificationRequest(identifier: Self.warningNotificationId, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
        logger.debug("Scheduled 30s warning in \(fireIn)s")
    }

    private func cancel30SecondWarning() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.warningNotificationId])
    }

    private func cancelAllNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(Self.notificationPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
        cancel30SecondWarning()
    }

    // MARK: - Extended Runtime Session

    private var extendedSessionDelegate: ExtendedSessionDelegate?

    private func startExtendedSession() {
        #if targetEnvironment(simulator)
        logger.debug("Extended runtime session skipped (simulator)")
        #else
        endExtendedSession()
        let delegate = ExtendedSessionDelegate(logger: logger, manager: self)
        let session = WKExtendedRuntimeSession()
        session.delegate = delegate
        session.start()
        extendedSession = session
        extendedSessionDelegate = delegate
        logger.debug("Extended runtime session requested")
        #endif
    }

    func restartExtendedSession() {
        guard isActive || awaitingAcknowledgment else { return }
        logger.debug("Restarting extended runtime session")
        startExtendedSession()
    }

    private func endExtendedSession() {
        guard let session = extendedSession else { return }
        if session.state == .running || session.state == .scheduled {
            session.invalidate()
        }
        extendedSession = nil
        extendedSessionDelegate = nil
    }

    // MARK: - Persistence

    private func saveDailyStats() {
        let today = Calendar.current.startOfDay(for: Date())
        let savedDateInterval = defaults.double(forKey: Keys.dailyDate)
        let savedDate = Date(timeIntervalSince1970: savedDateInterval)

        if Calendar.current.isDate(savedDate, inSameDayAs: today) {
            // Accumulate
            let existingRounds = defaults.integer(forKey: Keys.dailyRounds)
            let existingWork = defaults.double(forKey: Keys.dailyWorkSeconds)
            let existingMove = defaults.double(forKey: Keys.dailyMoveSeconds)
            defaults.set(existingRounds + completedRounds, forKey: Keys.dailyRounds)
            defaults.set(existingWork + totalWorkSeconds, forKey: Keys.dailyWorkSeconds)
            defaults.set(existingMove + totalMoveSeconds, forKey: Keys.dailyMoveSeconds)
        } else {
            // New day — update streak first
            updateStreak(lastDate: savedDate, today: today)
            defaults.set(completedRounds, forKey: Keys.dailyRounds)
            defaults.set(totalWorkSeconds, forKey: Keys.dailyWorkSeconds)
            defaults.set(totalMoveSeconds, forKey: Keys.dailyMoveSeconds)
            defaults.set(today.timeIntervalSince1970, forKey: Keys.dailyDate)
        }

        logger.debug("Daily stats saved: rounds=\(self.completedRounds), work=\(self.totalWorkSeconds)s, move=\(self.totalMoveSeconds)s")
    }

    private func updateStreak(lastDate: Date, today: Date) {
        let calendar = Calendar.current
        var streak = defaults.integer(forKey: Keys.streakCount)

        if calendar.isDate(lastDate, equalTo: today, toGranularity: .day) {
            // Same day, no streak change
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

// MARK: - Timer Target (avoids @objc on PomodoroManager)

private class TimerTarget: NSObject {
    let callback: () -> Void
    init(_ callback: @escaping () -> Void) { self.callback = callback }
    @objc func fire() { callback() }
}

// MARK: - Extended Runtime Session Delegate

class ExtendedSessionDelegate: NSObject, WKExtendedRuntimeSessionDelegate {
    private let logger: Logger
    private weak var manager: PomodoroManager?

    init(logger: Logger, manager: PomodoroManager) {
        self.logger = logger
        self.manager = manager
    }

    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        logger.debug("Extended runtime session did start")
    }

    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        logger.debug("Extended runtime session will expire — restarting")
        // Restart the session to keep haptics and timer alive
        Task { @MainActor in
            manager?.restartExtendedSession()
        }
    }

    func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: (any Error)?) {
        logger.debug("Extended runtime session invalidated: \(reason.rawValue)")
        // If still running a pomodoro, restart
        if reason == .expired {
            Task { @MainActor in
                manager?.restartExtendedSession()
            }
        }
    }
}
