import XCTest
@testable import ClipDrop

final class StorageServiceTests: XCTestCase {

    var storageService: StorageService!

    override func setUp() {
        super.setUp()
        storageService = StorageService.shared
    }

    func testRecordingsDirectoryExists() {
        let dir = storageService.recordingsDirectory
        XCTAssertTrue(FileManager.default.fileExists(atPath: dir.path), "Recordings directory should be created automatically")
    }

    func testRecordingsDirectoryIsInApplicationSupport() {
        let dir = storageService.recordingsDirectory
        XCTAssertTrue(dir.path.contains("Application Support/ClipDrop/recordings"))
    }

    func testVideoDirectoryURL() {
        let shortId = "testId12"
        let url = storageService.videoDirectory(for: shortId)
        XCTAssertTrue(url.path.hasSuffix(shortId))
    }

    func testVideoFileURL() {
        let shortId = "testId12"
        let url = storageService.videoFileURL(for: shortId)
        XCTAssertTrue(url.lastPathComponent == "video.mp4")
        XCTAssertTrue(url.path.contains(shortId))
    }

    func testDiskUsageReturnsNonNegative() {
        let usage = storageService.diskUsage()
        XCTAssertGreaterThanOrEqual(usage, 0)
    }
}
