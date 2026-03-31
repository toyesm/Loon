import SwiftData
import Foundation

@Model
final class VideoViewEvent {

    var id: UUID
    var video: Video?
    var watchDurationSeconds: Double?
    var completed: Bool
    var source: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        video: Video? = nil,
        watchDurationSeconds: Double? = nil,
        completed: Bool = false,
        source: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.video = video
        self.watchDurationSeconds = watchDurationSeconds
        self.completed = completed
        self.source = source
        self.createdAt = createdAt
    }
}
