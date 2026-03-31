import Foundation

extension Date {
    /// A human-readable relative time string such as "just now", "2 minutes ago",
    /// "3 hours ago", "yesterday", or a short date like "Mar 15".
    var relativeString: String {
        let now = Date()
        let elapsed = now.timeIntervalSince(self)

        // Guard against future dates.
        guard elapsed >= 0 else {
            return "just now"
        }

        let seconds = Int(elapsed)
        let minutes = seconds / 60
        let hours = minutes / 60

        if seconds < 60 {
            return "just now"
        }

        if minutes < 60 {
            return minutes == 1 ? "1 minute ago" : "\(minutes) minutes ago"
        }

        if hours < 24 {
            return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
        }

        let calendar = Calendar.current
        if calendar.isDateInYesterday(self) {
            return "yesterday"
        }

        let formatter = DateFormatter()
        // Show "Mar 15" style for older dates.
        if calendar.component(.year, from: self) == calendar.component(.year, from: now) {
            formatter.dateFormat = "MMM d"
        } else {
            formatter.dateFormat = "MMM d, yyyy"
        }
        return formatter.string(from: self)
    }
}
