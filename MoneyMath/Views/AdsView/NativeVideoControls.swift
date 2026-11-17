import UIKit
import AdsFramework

/// App-owned controls shared by native, custom native and carousel cards.
/// The SDK continues to own visibility policy, rendering and measurement.
final class NativeVideoControls: UIView, AdSterVideoListener {
    private let video: AdSterVideoController
    private let surface = UIButton(type: .custom)
    private let sound = UIButton(type: .system)
    private let learnMore = UIButton(type: .system)
    private let countdown = UILabel()
    private let progress = UIProgressView(progressViewStyle: .bar)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var failed = false
    private var resumeAfterPress = false
    private var holding = false
    private let click: () -> Void

    init(media: UIView, video: AdSterVideoController, click: @escaping () -> Void) {
        self.video = video
        self.click = click
        super.init(frame: .zero)
        clipsToBounds = true
        embedAdMedia(media, in: self)
        video.customControlsEnabled = true
        video.scaleMode = .aspectFill

        surface.tintColor = .white
        surface.imageView?.contentMode = .scaleAspectFit
        surface.addTarget(self, action: #selector(togglePlayback), for: .touchUpInside)
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
        surface.addGestureRecognizer(hold)
        sound.tintColor = .white
        sound.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        sound.layer.cornerRadius = 22
        sound.addTarget(self, action: #selector(toggleSound), for: .touchUpInside)
        learnMore.setTitle("Learn more", for: .normal)
        learnMore.tintColor = .white
        learnMore.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        learnMore.layer.cornerRadius = 8
        learnMore.addTarget(self, action: #selector(openAd), for: .touchUpInside)
        countdown.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        countdown.textColor = .white
        countdown.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        countdown.isUserInteractionEnabled = false
        progress.progressTintColor = .systemPink
        progress.trackTintColor = .darkGray
        progress.isUserInteractionEnabled = false
        spinner.color = .white
        spinner.isUserInteractionEnabled = false
        for view in [surface, sound, learnMore, countdown, progress, spinner] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            surface.leadingAnchor.constraint(equalTo: leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: trailingAnchor),
            surface.topAnchor.constraint(equalTo: topAnchor),
            surface.bottomAnchor.constraint(equalTo: bottomAnchor),
            sound.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sound.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            sound.widthAnchor.constraint(equalToConstant: 44),
            sound.heightAnchor.constraint(equalToConstant: 44),
            learnMore.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            learnMore.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            learnMore.widthAnchor.constraint(equalToConstant: 100),
            learnMore.heightAnchor.constraint(equalToConstant: 44),
            countdown.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            countdown.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            countdown.trailingAnchor.constraint(lessThanOrEqualTo: sound.leadingAnchor, constant: -4),
            progress.leadingAnchor.constraint(equalTo: leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: trailingAnchor),
            progress.bottomAnchor.constraint(equalTo: bottomAnchor),
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            video.listener = self
            refresh()
        } else {
            if video.listener === self { video.listener = nil }
            // Restore playback intent after an interrupted hold; visibility still pauses offscreen.
            if holding && resumeAfterPress { video.play() }
            holding = false
        }
    }

    private func refresh() {
        let ended = video.isCompleted
        let paused = !ended && !failed && !video.isPlaying && !video.isBuffering && video.currentTimeMs > 0
        surface.setImage(paused ? UIImage(systemName: "play.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 48)) : nil, for: .normal)
        surface.backgroundColor = paused ? UIColor.black.withAlphaComponent(0.25) : .clear
        surface.accessibilityLabel = video.isPlaying ? "Pause video" : "Resume video"
        surface.isEnabled = !ended && !failed
        sound.setImage(UIImage(systemName: ended ? "arrow.counterclockwise" : video.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"), for: .normal)
        sound.accessibilityLabel = ended ? "Replay video" : video.isMuted ? "Unmute video" : "Mute video"
        sound.isHidden = failed
        countdown.isHidden = ended
        progress.isHidden = ended || failed
        learnMore.isHidden = ended
        if video.isBuffering && !failed { spinner.startAnimating() } else { spinner.stopAnimating() }
        let remaining = max(0, video.durationMs - video.currentTimeMs + 999) / 1000
        countdown.text = failed ? "Ad — video unavailable" : video.durationMs > 0 ? String(format: " Ad : (%lld:%02lld) ", remaining / 60, remaining % 60) : " Ad "
        progress.progress = video.durationMs > 0 ? min(1, Float(video.currentTimeMs) / Float(video.durationMs)) : 0
    }

    @objc private func togglePlayback() {
        guard !holding else { return }
        if video.isPlaying { video.pause() } else { video.play() }
        refresh()
    }
    @objc private func toggleSound() {
        if video.isCompleted { failed = false; video.replay() }
        else if video.isMuted { video.unmute() } else { video.mute() }
        refresh()
    }
    @objc private func openAd() { click() }
    @objc private func longPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            holding = true
            resumeAfterPress = video.isPlaying
            video.pause()
        case .ended, .cancelled, .failed:
            if holding && resumeAfterPress { video.play() }
            holding = false
        default: break
        }
        refresh()
    }

    func onReady(durationMs: Int64, width: Int, height: Int) { failed = false; refresh() }
    func onStarted() { refresh() }
    func onPaused() { refresh() }
    func onResumed() { refresh() }
    func onCompleted() { refresh() }
    func onSkipped() { refresh() }
    func onBufferingStarted() { refresh() }
    func onBufferingFinished() { refresh() }
    func onMuted() { refresh() }
    func onUnmuted() { refresh() }
    func onProgress(currentTimeMs: Int64, durationMs: Int64) { refresh() }
    func onFailed(error: AdSterVideoError) { failed = true; refresh() }
}
