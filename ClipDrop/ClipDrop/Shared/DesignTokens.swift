import SwiftUI

// MARK: - Color Hex Extension

extension Color {
    /// Initialize a `Color` from a hex string (e.g. "#2563EB" or "2563EB").
    init(hex: String) {
        let sanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&rgb)

        let length = sanitized.count
        switch length {
        case 6:
            let r = Double((rgb >> 16) & 0xFF) / 255.0
            let g = Double((rgb >> 8) & 0xFF) / 255.0
            let b = Double(rgb & 0xFF) / 255.0
            self.init(red: r, green: g, blue: b)
        case 8:
            let r = Double((rgb >> 24) & 0xFF) / 255.0
            let g = Double((rgb >> 16) & 0xFF) / 255.0
            let b = Double((rgb >> 8) & 0xFF) / 255.0
            let a = Double(rgb & 0xFF) / 255.0
            self.init(red: r, green: g, blue: b, opacity: a)
        default:
            self.init(red: 0, green: 0, blue: 0)
        }
    }
}

// MARK: - Design Tokens

enum DesignTokens {

    // MARK: Colors

    enum Colors {
        static let primary = Color(hex: "#2563EB")
        static let primaryHover = Color(hex: "#1D4ED8")
        static let primaryLight = Color(hex: "#EFF6FF")
        static let success = Color(hex: "#16A34A")
        static let destructive = Color(hex: "#DC2626")
        static let textPrimary = Color(hex: "#0F172A")
        static let textSecondary = Color(hex: "#64748B")
        static let border = Color(hex: "#E2E8F0")
        static let background = Color(hex: "#F8FAFC")
    }

    // MARK: Typography

    enum Typography {
        static let titleFont = Font.system(size: 20, weight: .semibold)
        static let headingFont = Font.system(size: 16, weight: .semibold)
        static let bodyFont = Font.system(size: 14, weight: .regular)
        static let captionFont = Font.system(size: 12, weight: .regular)
        static let monoFont = Font.system(size: 13, design: .monospaced)
    }

    // MARK: Spacing

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
    }

    // MARK: Radii

    enum Radii {
        static let sm: CGFloat = 6
        static let md: CGFloat = 8
        static let lg: CGFloat = 12
        static let full: CGFloat = 9999
    }
}
