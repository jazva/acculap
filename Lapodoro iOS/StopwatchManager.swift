import Foundation
import SwiftUI
import os

@MainActor
class StopwatchManager: ObservableObject {
    static let shared = StopwatchManager()
    private let logger = Logger(subsystem: "com.jazva.Lapodoro", category: "StopwatchManager")

    @Published var isRunning = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var laps: [TimeInterval] = []
    private var timer: Timer?
    private var lastLapTime: TimeInterval = 0
    private var lastUpdateTime: Date = Date()
    private(set) var isInitialized = false

    init() {
        setupTimer()
    }

    private func setupTimer() {
        guard timer == nil else { return }
        timer = Timer(timeInterval: 0.01, target: self, selector: #selector(updateElapsedTime), userInfo: nil, repeats: true)
        RunLoop.main.add(timer!, forMode: .common)
        timer?.tolerance = 0.01
        updateElapsedTime()
        isInitialized = true
    }

    func startTimer() {
        if timer == nil { setupTimer() }
        isRunning = true
        lastUpdateTime = Date() - elapsedTime
        if laps.isEmpty {
            lastLapTime = 0
        } else if let lastLap = laps.last {
            lastLapTime = elapsedTime - lastLap
            laps.removeLast()
        }
        updateElapsedTime()
    }

    func stopTimer() {
        updateElapsedTime()
        isRunning = false
        recordLap()
    }

    @objc private func updateElapsedTime() {
        guard isRunning else { return }
        elapsedTime = Date().timeIntervalSince(lastUpdateTime)
    }

    func recordLap() {
        updateElapsedTime()
        let lapTime = elapsedTime - lastLapTime
        laps.append(lapTime)
        lastLapTime = elapsedTime
    }

    func reset() {
        isRunning = false
        elapsedTime = 0
        laps.removeAll()
        lastLapTime = 0
    }
}
