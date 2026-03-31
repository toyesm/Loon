import AppKit
import SwiftUI
import Observation

// MARK: - Recording Overlay Panel

/// A floating NSPanel that displays recording controls as a pill-shaped bar at
/// the bottom-center of the screen. Shows an elapsed timer, pause/resume button,
/// and stop button over a semi-transparent dark background with NSVisualEffectView.
///
/// The panel is non-activating (`.nonactivatingPanel`), stays above all windows
/// (`.floating` level), and cannot become the key window so it never steals focus.
final class RecordingOverlayPanel: NSPanel {

    // MARK: Properties

    private let appState: AppState

    // MARK: Initialization

    init(appState: AppState) {
        self.appState = appState

        let panelWidth: CGFloat = 260
        let panelHeight: CGFloat = 52

        // Position at bottom-center of the main screen.
        let screenFrame = NSScreen.main?.visibleFrame ?? .zero
        let originX = screenFrame.midX - panelWidth / 2
        let originY = screenFrame.minY + 40

        let contentRect = NSRect(x: originX, y: originY, width: panelWidth, height: panelHeight)

        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        configurePanel()
        setupContent()
    }

    // MARK: Configuration

    private func configurePanel() {
        level = .floating
        isFloatingPanel = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        hasShadow = true
        backgroundColor = .clear
        isOpaque = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        animationBehavior = .utilityWindow
    }

    private func setupContent() {
        let overlayView = RecordingOverlayContentView(appState: appState) { [weak self] in
            self?.orderOut(nil)
        }

        let hostingView = NSHostingView(rootView: overlayView)
        hostingView.frame = contentView?.bounds ?? .zero
        hostingView.autoresizingMask = [.width, .height]
        contentView?.addSubview(hostingView)
    }

    // MARK: - Show / Hide

    func showPanel() {
        orderFrontRegardless()
    }

    func hidePanel() {
        orderOut(nil)
    }

    // MARK: Overrides

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Recording Overlay Content View (SwiftUI)

/// The SwiftUI content rendered inside the overlay panel.
private struct RecordingOverlayContentView: View {

    let appState: AppState
    let onStop: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            // Timer display with recording indicator dot.
            timerDisplay

            Spacer()

            // Pause / Resume button.
            pauseResumeButton

            // Stop button.
            stopButton
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(overlayBackground)
        .clipShape(Capsule())
    }

    // MARK: Subviews

    private var timerDisplay: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(appState.recordingEngine.state == .paused ? Color.yellow : Color.red)
                .frame(width: 8, height: 8)

            Text(formattedTime)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.medium)
                .foregroundStyle(.white)
        }
    }

    private var pauseResumeButton: some View {
        Button {
            appState.togglePauseResume()
        } label: {
            Image(systemName: appState.isPaused ? "play.fill" : "pause.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(appState.isPaused ? "Resume Recording" : "Pause Recording")
    }

    private var stopButton: some View {
        Button {
            appState.stopRecording()
            onStop()
        } label: {
            Circle()
                .fill(Color.red)
                .frame(width: 28, height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white)
                        .frame(width: 10, height: 10)
                )
        }
        .buttonStyle(.plain)
        .help("Stop Recording")
    }

    private var overlayBackground: some View {
        ZStack {
            // NSVisualEffectView for frosted glass blur.
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)

            // Semi-transparent dark tint.
            Color.black.opacity(0.5)
        }
    }

    // MARK: Helpers

    private var formattedTime: String {
        let totalSeconds = Int(appState.recordingEngine.elapsedTime)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - Visual Effect Background

/// NSViewRepresentable that wraps NSVisualEffectView for use in SwiftUI.
private struct VisualEffectBackground: NSViewRepresentable {

    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}
