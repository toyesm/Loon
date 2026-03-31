import XCTest
@testable import ClipDrop

final class GoogleDriveServiceTests: XCTestCase {

    var service: GoogleDriveService!

    override func setUp() {
        super.setUp()
        service = GoogleDriveService()
    }

    override func tearDown() {
        service = nil
        super.tearDown()
    }

    func testInitialStateIsNotAuthenticated() {
        XCTAssertFalse(service.isAuthenticated)
    }

    func testInitialUploadProgressIsZero() {
        XCTAssertEqual(service.uploadProgress, 0)
    }

    func testSignOutClearsAuthentication() {
        service.signOut()
        XCTAssertFalse(service.isAuthenticated)
    }

    func testUploadWithoutAuthThrows() async {
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("test.mp4")
        FileManager.default.createFile(atPath: tempURL.path, contents: Data(), attributes: nil)

        do {
            _ = try await service.uploadAndShare(fileURL: tempURL, title: "Test")
            XCTFail("Should throw when not authenticated")
        } catch {
            // Expected: not authenticated error
        }

        try? FileManager.default.removeItem(at: tempURL)
    }
}
