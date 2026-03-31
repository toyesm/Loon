import SwiftUI
import AVKit

// MARK: - Video Player View

/// A SwiftUI wrapper around `AVPlayerView` with transport controls.
struct VideoPlayerView: View {

    // MARK: - Properties

    let fileURL: URL

    @State private var player: AVPlayer?
    @State private var isPlaying: Bool = false
    @State private var playbackSpeed: Float = 1.0
    @State private var volume: Float = 1.0
    @State private var currentTime: Double = 0.0
    @State private var duration: Double = 0.0
    @State private var isSeeking: Bool = false
    @State private var timeObserver: Any?

    private let availableSpeeds: [Float] = [0.5, 1.0, 1.5, 2.0]

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            playerRepresentable
            transportControls
        }
        .onAppear { setupPlayer() }
        .onDisappear { tearDownPlayer() }
        .onChange(of: fileURL) { _, newURL in
            replacePlayer(with: newURL)
        }
    }

    // MARK: - Player

    private var playerRepresentable: some View {
        PlayerNSViewRepresentable(player: player)
            .background(Color.black)
    }

    // MARK: - Transport Controls

    private var transportControls: some View {
        VStack(spacing: DesignTokens.Spacing.sm) {
            // Seek slider
            Slider(
                value: Binding(
                    get: { currentTime },
                    set: { newValue in
                        currentTime = newValue
                        seekTo(newValue)
                    }
                ),
                in: 0...max(duration, 1)
            )
            .controlSize(.small)

            HStack(spacing: DesignTokens.Spacing.md) {
                // Play / Pause
                Button {
                    togglePlayPause()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .help(isPlaying ? "Pause" : "Play")

                // Time label
                Text("\(formattedTime(currentTime)) / \(formattedTime(duration))")
                    .font(DesignTokens.Fonts.caption)
                    .foregroundStyle(DesignTokens.Colors.secondaryText)
                    .monospacedDigit()

                Spacer()

                // Speed controls
                HStack(spacing: DesignTokens.Spacing.xs) {
                    ForEach(availableSpeeds, id: \.self) { speed in
                        Button {
                            setSpeed(speed)
                        } label: {
                            Text(speedLabel(speed))
                                .font(DesignTokens.Fonts.captionBold)
                                .padding(.horizontal, DesignTokens.Spacing.sm)
                                .padding(.vertical, DesignTokens.Spacing.xxs)
                                .background(
                                    playbackSpeed == speed
                                        ? DesignTokens.Colors.accentPrimary.opacity(0.2)
                                        : Color.clear
                                )
                                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.CornerRadius.sm))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Volume
                HStack(spacing: DesignTokens.Spacing.xs) {
                    Image(systemName: volumeIcon)
                        .font(.system(size: 12))
                        .foregroundStyle(DesignTokens.Colors.secondaryText)
                        .frame(width: 16)

                    Slider(
                        value: Binding(
                            get: { Double(volume) },
                            set: { newValue in
                                volume = Float(newValue)
                                player?.volume = volume
                            }
                        ),
                        in: 0...1
                    )
                    .frame(width: 80)
                    .controlSize(.mini)
                }

                // Fullscreen
                Button {
                    toggleFullscreen()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Toggle Fullscreen")
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.md)
        .padding(.vertical, DesignTokens.Spacing.sm)
        .background(DesignTokens.Colors.cardBackground)
    }

    // MARK: - Volume Icon

    private var volumeIcon: String {
        if volume <= 0 {
            return "speaker.slash.fill"
        } else if volume < 0.5 {
            return "speaker.wave.1.fill"
        } else {
            return "speaker.wave.2.fill"
        }
    }

    // MARK: - Player Setup

    private func setupPlayer() {
        let avPlayer = AVPlayer(url: fileURL)
        avPlayer.volume = volume
        player = avPlayer

        // Observe time
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = avPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            guard !isSeeking else { return }
            currentTime = time.seconds
        }

        // Observe duration
        Task { @MainActor in
            if let asset = avPlayer.currentItem?.asset {
                let dur = try? await asset.load(.duration)
                if let dur, dur.isNumeric {
                    duration = dur.seconds
                }
            }
        }

        // Loop or stop at end
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: avPlayer.currentItem,
            queue: .main
        ) { _ in
            isPlaying = false
            avPlayer.seek(to: .zero)
            currentTime = 0
        }
    }

    private func tearDownPlayer() {
        if let observer = timeObserver, let avPlayer = player {
            avPlayer.removeTimeObserver(observer)
        }
        player?.pause()
        player = nil
        timeObserver = nil
    }

    private func replacePlayer(with url: URL) {
        tearDownPlayer()
        setupPlayer()
    }

    // MARK: - Playback Actions

    private func togglePlayPause() {
        guard let avPlayer = player else { return }
        if isPlaying {
            avPlayer.pause()
        } else {
            avPlayer.play()
            avPlayer.rate = playbackSpeed
        }
        isPlaying.toggle()
    }

    private func setSpeed(_ speed: Float) {
        playbackSpeed = speed
        if isPlaying {
            player?.rate = speed
        }
    }

    private func seekTo(_ seconds: Double) {
        isSeeking = true
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player?.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
            DispatchQueue.main.async {
                isSeeking = false
            }
        }
    }

    private func toggleFullscreen() {
        guard let window = NSApp.keyWindow else { return }
        window.toggleFullScreen(nil)
    }

    // MARK: - Formatting

    private func formattedTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }

    private func speedLabel(_ speed: Float) -> String {
        if speed == Float(Int(speed)) {
            return "\(Int(speed))×"
        }
        return String(format: "%.1f×", speed)
    }
}

// MARK: - NSViewRepresentable

/// Wraps `AVPlayerView` for use in SwiftUI.
private struct PlayerNSViewRepresentable: NSViewRepresentable {

    let player: AVPlayer?

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .none // We provide our own controls.
        view.player = player
        view.allowsPictureInPicturePlayback = true
        return view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        nsView.player = player
    }
}

// MARK: - Preview

#Preview {
    VideoPlayerView(fileURL: URL(fileURLWithPath: "/tmp/test.mov"))
        .frame(width: 640, height: 420)
}
