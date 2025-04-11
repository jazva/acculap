import Foundation
import SwiftUI
import os

class StopwatchManager: ObservableObject {
    static let shared = StopwatchManager()
    private let logger = Logger(subsystem: "com.jazva.AccuLap", category: "StopwatchManager")
    
    @Published var isRunning = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var laps: [TimeInterval] = []
    private var timer: Timer?
    private var lastLapTime: TimeInterval = 0
    private var lastUpdateTime: Date = Date()
    private let initializationSemaphore = DispatchSemaphore(value: 0)
    private(set) var isInitialized = false

    init() {
        logger.debug("Initializing StopwatchManager")
        // Perform synchronous initialization on the main thread
        if Thread.isMainThread {
            self.setupTimer()
        } else {
            DispatchQueue.main.sync {
                self.setupTimer()
            }
        }
    }
    
    private func setupTimer() {
        guard timer == nil else {
            logger.debug("Timer already initialized")
            return
        }
        
        logger.debug("Setting up timer")
        timer = Timer(timeInterval: 0.01, target: self, selector: #selector(updateElapsedTime), userInfo: nil, repeats: true)
        
        RunLoop.main.add(timer!, forMode: .common)
        timer?.tolerance = 0.01
        updateElapsedTime()
        isInitialized = true
        logger.debug("Timer setup complete")
    }

    func startTimer() {
        if !Thread.isMainThread {
                DispatchQueue.main.sync {
                    self.startTimer()
                }
                return
        }
        logger.debug("Starting timer: elapsedTime=\(self.elapsedTime)")
        
        // Ensure timer is properly set up
        if timer == nil {
            setupTimer()
        }
        
        isRunning = true
        lastUpdateTime = Date() - elapsedTime
        
        // Safer handling of laps array
        if laps.isEmpty {
            lastLapTime = 0
        } else if let lastLap = laps.last {
            lastLapTime = elapsedTime - lastLap
            laps.removeLast()
        }
        
        updateElapsedTime()
        logger.debug("Timer started successfully")
    }


    func stopTimer() {
        logger.debug("Stopping timer")
        updateElapsedTime()
        isRunning = false
        recordLap() // Finish the last lap
        logger.debug("Timer stopped successfully")
    }

    @objc private func updateElapsedTime() {
        guard isRunning else { return }
        elapsedTime = Date().timeIntervalSince(lastUpdateTime)
    }

    func recordLap() {
        if !Thread.isMainThread {
                DispatchQueue.main.sync {
                    self.recordLap()
                }
                return
        }
        logger.debug("Recording lap at elapsedTime=\(self.elapsedTime)")
        updateElapsedTime()
        let lapTime = elapsedTime - lastLapTime
        laps.append(lapTime)
        lastLapTime = elapsedTime
        logger.debug("Lap recorded successfully: lapTime=\(lapTime)")
    }

    func reset() {
        logger.debug("Resetting timer")
        isRunning = false
        elapsedTime = 0
        laps.removeAll()
        lastLapTime = 0
        logger.debug("Timer reset complete")
    }
}
