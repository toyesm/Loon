import AppKit
import AVFoundation

// MARK: - Camera Bubble Panel

/// A floating, circular NSPanel that displays a live camera preview as a draggable
/// picture-in-picture bubble. Defaults to ~160px diameter, positioned at bottom-right.
///
/// Uses an `AVCaptureVideoPreviewLayer` for zero-latency live preview. The panel
/// is non-activating, stays above all windows, and supports drag-to-reposition.
final class CameraBubblePanel: NSPanel {

    // MARK: Properties

    private let bubbleDiameter: CGFloat
    private var previewLayer: AVCaptureVideoPreviewLayer?

    // MARK: Initialization

    /// Creates a camera bubble panel.
    ///
    /// - Parameters:
    ///   - session: The AVCaptureSession to use for the live camera preview.
    ///   - diameter: The diameter of the circular bubble in points. Defaults to 160.
    init(session: AVCaptureSession, diameter: CGFloat = 160) {
        self.bubbleDiameter = diameter

        // Position at bottom-right of the main screen with padding.
        let padding: CGFloat = 24
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let originX = screenFrame.maxX - diameter - padding
        let originY = screenFrame.minY + padding

        let contentRect = NSRect(x: originX, y: originY, width: diameter, height: diameter)

        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        configurePanel()
        setupPreviewLayer(session: session)
        applyCircularMask()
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

    private func setupPreviewLayer(session: AVCaptureSession) {
        let containerView = NSView(frame: NSRect(
            origin: .zero,
            size: NSSize(width: bubbleDiameter, height: bubbleDiameter)
        ))
        containerView.wantsLayer = true
        containerView.layer?.backgroundColor = NSColor.black.cgColor
        containerView.layer?.cornerRadius = bubbleDiameter / 2
        containerView.layer?.masksToBounds = true

        // Add a subtle white border.
        containerView.layer?.borderWidth = 2
        containerView.layer?.borderColor = NSColor.white.withAlphaComponent(0.3).cgColor

        // AVCaptureVideoPreviewLayer for live camera feed.
        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = containerView.bounds
        preview.cornerRadius = bubbleDiameter / 2
        preview.masksToBounds = true

        containerView.layer?.addSublayer(preview)
        previewLayer = preview

        contentView = containerView
    }

    private func applyCircularMask() {
        // The content view's layer is already clipped via cornerRadius.
        // Apply a circular shape mask for proper window-level hit-testing.
        guard let contentView else { return }

        let maskLayer = CAShapeLayer()
        let circlePath = CGPath(
            ellipseIn: CGRect(origin: .zero, size: CGSize(width: bubbleDiameter, height: bubbleDiameter)),
            transform: nil
        )
        maskLayer.path = circlePath
        contentView.layer?.mask = maskLayer
    }

    // MARK: - Show / Hide

    func showPanel() {
        orderFrontRegardless()
    }

    func hidePanel() {
        orderOut(nil)
    }

    // MARK: - Layout

    override func layoutIfNeeded() {
        super.layoutIfNeeded()
        previewLayer?.frame = contentView?.bounds ?? .zero
    }

    // MARK: Overrides

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Allows the user to drag the bubble anywhere on screen.
    override func mouseDragged(with event: NSEvent) {
        let currentOrigin = frame.origin
        let newOrigin = NSPoint(
            x: currentOrigin.x + event.deltaX,
            y: currentOrigin.y - event.deltaY
        )
        setFrameOrigin(newOrigin)
    }
}
