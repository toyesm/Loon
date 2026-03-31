import SwiftData
import Foundation

// MARK: - Recording Status

enum RecordingStatus: String, Codable, CaseIterable {
    case recording
    case processing
    case ready
    case failed
}

// NOTE: RecordingMode is defined in App/AppState.swift

// MARK: - Video Model

@Model
final class Video {

    @Attribute(.unique) var id: UUID
    @Attribute(.unique) var shortId: String
    var title: String
    var videoDescription: String?
    var filePath: String
    var thumbnailPath: String?
    var durationSeconds: Double?
    var resolution: String?
    var fileSize: Int64?
    var status: RecordingStatus
    var recordingMode: RecordingMode
    var driveFileId: String?
    var driveShareLink: String?
    var isUploaded: Bool
    var viewCount: Int
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade) var views: [VideoViewEvent]

    init(
        id: UUID = UUID(),
        shortId: String = Video.generateShortId(),
        title: String = "Untitled Recording",
        videoDescription: String? = nil,
        filePath: String,
        thumbnailPath: String? = nil,
        durationSeconds: Double? = nil,
        resolution: String? = nil,
        fileSize: Int64? = nil,
        status: RecordingStatus = .recording,
        recordingMode: RecordingMode = .screenAndCamera,
        driveFileId: String? = nil,
        driveShareLink: String? = nil,
        isUploaded: Bool = false,
        viewCount: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        views: [VideoViewEvent] = []
    ) {
        self.id = id
        self.shortId = shortId
        self.title = title
        self.videoDescription = videoDescription
        self.filePath = filePath
        self.thumbnailPath = thumbnailPath
        self.durationSeconds = durationSeconds
        self.resolution = resolution
        self.fileSize = fileSize
        self.status = status
        self.recordingMode = recordingMode
        self.driveFileId = driveFileId
        self.driveShareLink = driveShareLink
        self.isUploaded = isUploaded
        self.viewCount = viewCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.views = views
    }

    // MARK: - Short ID Generation

    /// Generates an 8-character nanoid-style identifier using URL-safe characters.
    static func generateShortId(length: Int = 8) -> String {
        let alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_-"
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }
}
