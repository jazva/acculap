import XCTest
@testable import AccuLap_Watch_App

// Mark the entire test class as running on the main actor
@MainActor
class ToggleTimerIntentTests: XCTestCase {
    var stopwatchManager: StopwatchManager!
    var intent: ToggleTimerIntent!
    
    @MainActor
    override func setUp() async throws {
        // Need to use await AND try with super.setUp()
        try await super.setUp()
        // Create a fresh instance of StopwatchManager for each test
        stopwatchManager = StopwatchManager.shared
        // Ensure it's in a reset state
        stopwatchManager.reset()
        
        // Create the intent to test
        intent = ToggleTimerIntent()
    }
    
    @MainActor
    override func tearDown() async throws {
        // Clean up after each test
        //stopwatchManager.reset()
        print("teardown")
        stopwatchManager = nil
        intent = nil
        try await super.tearDown()
    }
    
    @MainActor
    func testPerformStartsTimerWhenStopped() async throws {
        // Arrange
        XCTAssertFalse(stopwatchManager.isRunning, "Timer should be stopped initially")
        
        // Act
        let result = try await intent.perform()
        
        // Assert
        XCTAssertTrue(stopwatchManager.isRunning, "Timer should be running after perform")
        // You can also check the result dialog if needed
    }
    
    @MainActor
    func testPerformRecordsLapWhenRunning() async throws {
        // Arrange
        stopwatchManager.startTimer()
        XCTAssertTrue(stopwatchManager.isRunning, "Timer should be running initially")
        XCTAssertEqual(stopwatchManager.laps.count, 0, "Should have no laps initially")
        
        // Act
        let result = try await intent.perform()
        
        // Assert
        XCTAssertTrue(stopwatchManager.isRunning, "Timer should still be running after perform")
        XCTAssertEqual(stopwatchManager.laps.count, 1, "Should have recorded one lap")
    }
 
    @MainActor
    func testRepeatedIntentPerformance() async throws {
        // Arrange
        let executionCount = 4
        let delaySeconds: TimeInterval = 3
        
        // Act
        for i in 0..<executionCount {
            print("Executing intent #\(i+1)")
            
            // Store lap count before execution
            let previousLapCount = stopwatchManager.laps.count
            
            // Perform the intent
            let result = try await intent.perform()
            
            // Verify the result of each execution
            if i == 0 {
                // First execution should start the timer but not record any laps
                XCTAssertTrue(stopwatchManager.isRunning, "Timer should start running on first execution")
                XCTAssertEqual(stopwatchManager.laps.count, 0, "No laps should be recorded on first execution")
                print("First execution: Timer started, no laps yet")
            } else {
                // Subsequent executions should record a lap
                XCTAssertTrue(stopwatchManager.isRunning, "Timer should remain running")
                XCTAssertEqual(stopwatchManager.laps.count, i, "Should have recorded \(i) laps after \(i+1) executions")
                print("Execution #\(i+1): Timer running, \(stopwatchManager.laps.count) laps recorded")
            }
            
            // Wait 3 seconds before the next execution (except for the last one)
            if i < executionCount - 1 {
                try await Task.sleep(for: .seconds(delaySeconds))
            }
        }
        
        // Assert the final state
        XCTAssertEqual(stopwatchManager.laps.count, executionCount - 1,
                      "Should have recorded laps for all but the first execution")
        
        // Check the sum of all laps
        let lapSum = stopwatchManager.laps.reduce(0, +)
        print("Total of all laps: \(lapSum) seconds")
        print("Total elapsed time: \(stopwatchManager.elapsedTime) seconds")
        
        // The sum of all laps should be approximately 9 seconds (3 laps of ~3 seconds each)
        XCTAssertEqual(lapSum, 9.0, accuracy: 0.05, "Sum of all laps should be around 9 seconds (3 laps of ~3 seconds each)")
        
        // Total elapsed time should be around 12 seconds (4 executions with 3 second gaps)
        XCTAssertEqual(stopwatchManager.elapsedTime, 9.0, accuracy: 0.05, "Total elapsed time should be around 12 seconds")
        
        // The difference between total time and lap sum should be approximately the time of the first lap (~3 seconds)
        let timeDifference = stopwatchManager.elapsedTime - lapSum
        XCTAssertEqual(timeDifference, 0.0, accuracy: 0.00005, "Difference between total time and lap sum should be around 0")
    }
}
