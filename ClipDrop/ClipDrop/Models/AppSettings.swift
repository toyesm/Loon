import Foundation
import SwiftUI

// MARK: - Video Quality

enum VideoQuality: String, Codable, CaseIterable, Identifiable {
    case low
    case medium
    case high

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .low: return "Low (720p)"
        case .medium: return "Medium (1080p)"
        case .high: return "High (4K)"
        }
    }
}

// MARK: - App Settings

final class AppSettings: ObservableObject {

    static let shared = AppSettings()

    private enum Keys {
        static let storageLocation = "clipdrop.storageLocation"
        static let defaultRecordingMode = "clipdrop.defaultRecordingMode"
        static let videoQuality = "clipdrop.videoQuality"
        static let showCountdown = "clipdrop.showCountdown"
        static let countdownDuration = "clipdrop.countdownDuration"
        static let launchAtLogin = "clipdrop.launchAtLogin"
        static let googleDriveConnected = "clipdrop.googleDriveConnected"
        static let autoUploadToDrive = "clipdrop.autoUploadToDrive"
    }

    private let defaults: UserDefaults

    // MARK: - Default Storage Location

    static var defaultStorageURL: URL {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        return appSupport.appendingPathComponent("ClipDrop", isDirectory: true)
    }

    // MARK: - Properties

    var storageLocation: URL {
        get {
            if let path = defaults.string(forKey: Keys.storageLocation) {
                return URL(fileURLWithPath: path)
            }
            return AppSettings.defaultStorageURL
        }
        set {
            defaults.set(newValue.path, forKey: Keys.storageLocation)
            objectWillChange.send()
        }
    }

    var defaultRecordingMode: RecordingMode {
        get {
            guard let raw = defaults.string(forKey: Keys.defaultRecordingMode),
                  let mode = RecordingMode(rawValue: raw) else {
                return .screenAndCamera
            }
            return mode
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.defaultRecordingMode)
            objectWillChange.send()
        }
    }

    var videoQuality: VideoQuality {
        get {
            guard let raw = defaults.string(forKey: Keys.videoQuality),
                  let quality = VideoQuality(rawValue: raw) else {
                return .high
            }
            return quality
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.videoQuality)
            objectWillChange.send()
        }
    }

    var showCountdown: Bool {
        get { defaults.bool(forKey: Keys.showCountdown) }
        set {
            defaults.set(newValue, forKey: Keys.showCountdown)
            objectWillChange.send()
        }
    }

    var countdownDuration: Int {
        get {
            let value = defaults.integer(forKey: Keys.countdownDuration)
            return value > 0 ? value : 3
        }
        set {
            defaults.set(max(1, newValue), forKey: Keys.countdownDuration)
            objectWillChange.send()
        }
    }

    var launchAtLogin: Bool {
        get { defaults.bool(forKey: Keys.launchAtLogin) }
        set {
            defaults.set(newValue, forKey: Keys.launchAtLogin)
            objectWillChange.send()
        }
    }

    var googleDriveConnected: Bool {
        get { defaults.bool(forKey: Keys.googleDriveConnected) }
        set {
            defaults.set(newValue, forKey: Keys.googleDriveConnected)
            objectWillChange.send()
        }
    }

    var autoUploadToDrive: Bool {
        get { defaults.bool(forKey: Keys.autoUploadToDrive) }
        set {
            defaults.set(newValue, forKey: Keys.autoUploadToDrive)
            objectWillChange.send()
        }
    }

    // MARK: - Initialization

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let defaultStoragePath = AppSettings.defaultStorageURL.path

        defaults.register(defaults: [
            Keys.storageLocation: defaultStoragePath,
            Keys.defaultRecordingMode: RecordingMode.screenAndCamera.rawValue,
            Keys.videoQuality: VideoQuality.high.rawValue,
            Keys.showCountdown: true,
            Keys.countdownDuration: 3,
            Keys.launchAtLogin: false,
            Keys.googleDriveConnected: false,
            Keys.autoUploadToDrive: false,
        ])
    }

    // MARK: - Helpers

    /// Ensures the storage directory exists on disk, creating it if necessary.
    func ensureStorageDirectoryExists() throws {
        try FileManager.default.createDirectory(
            at: storageLocation,
            withIntermediateDirectories: true
        )
    }

    /// Resets all settings to their default values.
    func resetToDefaults() {
        let allKeys = [
            Keys.storageLocation,
            Keys.defaultRecordingMode,
            Keys.videoQuality,
            Keys.showCountdown,
            Keys.countdownDuration,
            Keys.launchAtLogin,
            Keys.googleDriveConnected,
            Keys.autoUploadToDrive,
        ]
        for key in allKeys {
            defaults.removeObject(forKey: key)
        }
        objectWillChange.send()
    }
}
