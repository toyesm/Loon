import XCTest
@testable import ClipDrop

final class RecordingEngineTests: XCTestCase {

    var engine: RecordingEngine!

    override func setUp() {
        super.setUp()
        engine = RecordingEngine()
    }

    override func tearDown() {
        engine = nil
        super.tearDown()
    }

    func testInitialStateIsIdle() {
        XCTAssertEqual(engine.state, .idle)
    }

    func testInitialElapsedTimeIsZero() {
        XCTAssertEqual(engine.elapsedTime, 0)
    }

    func testDefaultModeIsScreenAndCamera() {
        XCTAssertEqual(engine.currentMode, .screenAndCamera)
    }

    func testPauseFromIdleDoesNothing() {
        engine.pauseRecording()
        XCTAssertEqual(engine.state, .idle, "Pausing from idle should not change state")
    }

    func testResumeFromIdleDoesNothing() {
        engine.resumeRecording()
        XCTAssertEqual(engine.state, .idle, "Resuming from idle should not change state")
    }
}
