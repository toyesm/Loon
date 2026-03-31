import SwiftUI

struct LoadingIndicator: View {
    var label: String?

    var body: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            ProgressView()
                .controlSize(.regular)

            if let label {
                Text(label)
                    .font(DesignTokens.Typography.captionFont)
                    .foregroundColor(DesignTokens.Colors.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
