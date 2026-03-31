import Foundation

extension TimeInterval {
    /// Formats the time interval as a duration string.
    ///
    /// - Returns `"mm:ss"` for durations under one hour (e.g. `"03:45"`).
    /// - Returns `"hh:mm:ss"` for durations of one hour or more (e.g. `"1:23:05"`).
    var formattedDuration: String {
        let totalSeconds = Int(self.rounded())
        guard totalSeconds >= 0 else { return "0:00" }

        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
}
