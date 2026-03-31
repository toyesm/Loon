import SwiftUI

// MARK: - Toast Style

enum ToastStyle {
    case info
    case success
    case error

    var defaultIcon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .info: return DesignTokens.Colors.primary
        case .success: return DesignTokens.Colors.success
        case .error: return DesignTokens.Colors.destructive
        }
    }
}

// MARK: - Toast View

struct ToastView: View {
    let message: String
    var icon: String?
    var style: ToastStyle = .info

    @Binding var isPresented: Bool

    private var resolvedIcon: String {
        icon ?? style.defaultIcon
    }

    var body: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Image(systemName: resolvedIcon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(style.accentColor)

            Text(message)
                .font(DesignTokens.Typography.bodyFont)
                .foregroundColor(DesignTokens.Colors.textPrimary)
                .lineLimit(2)

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(DesignTokens.Colors.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm + 2)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                .fill(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.Radii.md)
                        .stroke(DesignTokens.Colors.border, lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .transition(.move(edge: .top).combined(with: .opacity))
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                dismiss()
            }
        }
    }

    private func dismiss() {
        withAnimation(.easeInOut(duration: 0.25)) {
            isPresented = false
        }
    }
}

// MARK: - Toast Modifier

struct ToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String
    var icon: String?
    var style: ToastStyle

    func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content

            if isPresented {
                ToastView(
                    message: message,
                    icon: icon,
                    style: style,
                    isPresented: $isPresented
                )
                .padding(.horizontal, DesignTokens.Spacing.xl)
                .padding(.top, DesignTokens.Spacing.md)
                .zIndex(999)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isPresented)
    }
}

extension View {
    /// Presents a toast notification that slides in from the top and auto-dismisses
    /// after 3 seconds.
    func toast(
        isPresented: Binding<Bool>,
        message: String,
        icon: String? = nil,
        style: ToastStyle = .info
    ) -> some View {
        modifier(
            ToastModifier(
                isPresented: isPresented,
                message: message,
                icon: icon,
                style: style
            )
        )
    }
}
