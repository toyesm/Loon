import Foundation

extension URL {
    /// Returns the file size in bytes, or `nil` if the size cannot be determined.
    var fileSize: Int64? {
        guard isFileURL else { return nil }
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: path)
            return attributes[.size] as? Int64
        } catch {
            return nil
        }
    }

    /// Returns a human-readable file size string (e.g. "1.2 MB").
    var formattedFileSize: String {
        guard let bytes = fileSize else { return "0 B" }
        return Self.formatBytes(bytes)
    }

    /// Formats a byte count into a human-readable string using base-1000 units.
    static func formatBytes(_ bytes: Int64) -> String {
        let units = ["B", "KB", "MB", "GB"]
        var value = Double(bytes)
        var unitIndex = 0

        while value >= 1000, unitIndex < units.count - 1 {
            value /= 1000
            unitIndex += 1
        }

        if unitIndex == 0 {
            return "\(bytes) B"
        }

        return String(format: "%.1f %@", value, units[unitIndex])
    }
}
