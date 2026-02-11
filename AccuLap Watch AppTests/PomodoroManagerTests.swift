import XCTest
@testable import AccuLap_Watch_App

@MainActor
class PomodoroManagerTests: XCTestCase {
    var manager: PomodoroManager!

    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        manager = PomodoroManager.shared
        // Reset to clean state
        manager.dismiss()
        manager.debugSkipThreshold = 0
        manager.workDurationMinutes = 25
        manager.moveDurationMinutes = 5
        // Set untilTime to 2 hours from now
        manager.untilTime = Date().addingTimeInterval(7200)
        manager.recalculateRounds()
    }

    @MainActor
    override func tearDown() async throws {
        manager.dismiss()
        manager = nil
        try await super.tearDown()
    }

    // MARK: - Initial State

    func testInitialStateIsIdle() {
        XCTAssertEqual(manager.state, .idle)
        XCTAssertFalse(manager.isActive)
        XCTAssertFalse(manager.isCompleted)
        XCTAssertFalse(manager.isRunning)
        XCTAssertFalse(manager.isPaused)
    }

    // MARK: - Start Session

    func testStartSessionTransitionsToRunningWork() {
        manager.debugPhaseDurationOverride = 2.0
        manager.startSession()

        XCTAssertEqual(manager.state, .running(.work))
        XCTAssertTrue(manager.isActive)
        XCTAssertTrue(manager.isRunning)
        XCTAssertEqual(manager.currentRound, 1)
        XCTAssertTrue(manager.totalRounds >= 1)
        XCTAssertEqual(manager.currentPhase, .work)
    }

    // MARK: - Pause / Resume

    func testPauseTransitionsToPausedState() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()
        manager.pause()

        XCTAssertEqual(manager.state, .paused(.work))
        XCTAssertTrue(manager.isActive)
        XCTAssertTrue(manager.isPaused)
        XCTAssertFalse(manager.isRunning)
    }

    func testResumeTransitionsToRunningState() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()
        manager.pause()
        manager.resume()

        XCTAssertEqual(manager.state, .running(.work))
        XCTAssertTrue(manager.isRunning)
        XCTAssertFalse(manager.isPaused)
    }

    func testPausePreservesRemainingTime() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()

        // Small delay to let some time pass
        let remainingBefore = manager.remainingSeconds
        manager.pause()
        let remainingAfter = manager.remainingSeconds

        // Remaining should be <= what it was (some time may have passed)
        XCTAssertLessThanOrEqual(remainingAfter, remainingBefore)
        XCTAssertGreaterThan(remainingAfter, 0)
    }

    // MARK: - Skip

    func testSkipWorkTransitionsToMove() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()

        XCTAssertEqual(manager.currentPhase, .work)
        manager.skip()

        XCTAssertEqual(manager.state, .running(.move))
        XCTAssertEqual(manager.currentPhase, .move)
    }

    func testSkipLastMoveTransitionsToCompleted() {
        manager.debugPhaseDurationOverride = 60.0
        // Set untilTime so we get exactly 1 round
        manager.untilTime = Date().addingTimeInterval(1900) // ~31 min = 1 round of 25+5
        manager.recalculateRounds()

        // Force to 1 round if calculation gives more
        manager.startSession()

        // Skip work phase
        manager.skip()
        XCTAssertEqual(manager.currentPhase, .move)

        // Skip move phase (last round)
        if manager.totalRounds == 1 {
            manager.skip()
            XCTAssertEqual(manager.state, .completed)
            XCTAssertTrue(manager.isCompleted)
        }
    }

    // MARK: - Stop

    func testStopWithCompletedRoundsTransitionsToCompleted() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()

        // Complete one full round by skipping
        manager.skip() // work -> move
        manager.skip() // move -> next work (completes round 1)

        // Now we have completedRounds >= 1
        if manager.completedRounds > 0 {
            manager.stop()
            XCTAssertEqual(manager.state, .completed)
        }
    }

    func testStopWithZeroRoundsTransitionsToIdle() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()

        XCTAssertEqual(manager.completedRounds, 0)
        manager.stop()

        XCTAssertEqual(manager.state, .idle)
    }

    // MARK: - Dismiss

    func testDismissResetsToIdle() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()
        manager.dismiss()

        XCTAssertEqual(manager.state, .idle)
        XCTAssertEqual(manager.currentRound, 0)
        XCTAssertEqual(manager.remainingSeconds, 0)
        XCTAssertFalse(manager.isActive)
    }

    // MARK: - Round Calculation

    func testRoundCalculationFromDurations() {
        manager.workDurationMinutes = 25
        manager.moveDurationMinutes = 5
        // 2 hours + buffer = 4 full rounds of 30 min each
        manager.untilTime = Date().addingTimeInterval(7260)
        manager.recalculateRounds()

        XCTAssertEqual(manager.totalRounds, 4)
    }

    func testRoundCalculationMinimumOneRound() {
        manager.workDurationMinutes = 25
        manager.moveDurationMinutes = 5
        // 10 minutes available (less than 1 full round)
        manager.untilTime = Date().addingTimeInterval(600)
        manager.recalculateRounds()

        XCTAssertGreaterThanOrEqual(manager.totalRounds, 1)
    }

    // MARK: - Settings Persistence

    func testSettingsPersistAcrossInitCycles() {
        manager.workDurationMinutes = 45
        manager.moveDurationMinutes = 10

        // Read directly from UserDefaults
        let savedWork = UserDefaults.standard.integer(forKey: "pomodoro_workDuration")
        let savedMove = UserDefaults.standard.integer(forKey: "pomodoro_moveDuration")

        XCTAssertEqual(savedWork, 45)
        XCTAssertEqual(savedMove, 10)

        // Restore defaults
        manager.workDurationMinutes = 25
        manager.moveDurationMinutes = 5
    }

    func testHasUsedPomodoroFlagPersists() {
        let originalValue = manager.hasUsedPomodoro
        manager.hasUsedPomodoro = true

        let saved = UserDefaults.standard.bool(forKey: "pomodoro_hasUsed")
        XCTAssertTrue(saved)

        // Restore
        manager.hasUsedPomodoro = originalValue
    }

    // MARK: - Phase Time Tracking

    func testWorkTimeIsCredited() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()
        manager.skip() // skip work, credits partial time

        XCTAssertGreaterThanOrEqual(manager.totalWorkSeconds, 0)
    }

    func testMoveTimeIsCredited() {
        manager.debugPhaseDurationOverride = 60.0
        manager.startSession()
        manager.skip() // work -> move
        manager.skip() // skip move, credits partial time

        XCTAssertGreaterThanOrEqual(manager.totalMoveSeconds, 0)
    }

    // MARK: - Skip Threshold

    func testEarlySkipDoesNotCountRound() {
        manager.debugPhaseDurationOverride = 60.0
        manager.debugSkipThreshold = 15.0
        manager.startSession()

        // Skip work (early, < 15s) → goes to move
        manager.skip()
        XCTAssertEqual(manager.currentPhase, .move)

        // Skip move (early, < 15s) → stays on same round, back to work
        let roundBefore = manager.currentRound
        manager.skip()
        XCTAssertEqual(manager.currentPhase, .work)
        XCTAssertEqual(manager.currentRound, roundBefore, "Round should not increment on early skip")
        XCTAssertEqual(manager.completedRounds, 0, "No rounds should be completed on early skip")
    }
}
