// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Services\PlayerController.swift
import AVFoundation
import Foundation
import MediaPlayer

@MainActor
final class PlayerController: ObservableObject {
    static let shared = PlayerController()

    @Published var currentDetail: VideoDetail?
    @Published var currentItem: VideoItem?
    @Published var isPlaying = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var selectedQuality: String = "1080p"
    @Published var audioOnly = false
    @Published var playbackRate: Float = 1.0
    @Published var sponsorSegments: [SponsorSegment] = []
    @Published var rydStats = RYDStats(likes: 0, dislikes: 0)
    @Published var sbToast: String?
    @Published var showFullPlayer = false

    let videoPlayer = AVPlayer()
    let audioPlayer = AVPlayer()

    private var dualMode = false
    private var timeObserver: Any?
    private weak var observedPlayer: AVPlayer?
    private var lastSkippedUUID = ""

    private init() {
        configureAudioSession()
        setupRemoteCommands()
        videoPlayer.isMuted = true
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [])
        try? session.setActive(true)
    }

    private func setupRemoteCommands() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        cc.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let pos = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: pos.positionTime) }
            return .success
        }
    }

    func loadVideo(_ item: VideoItem) {
        currentItem = item
        showFullPlayer = true
        isLoading = true
        errorMessage = nil
        sponsorSegments = []
        lastSkippedUUID = ""
        LibraryStore.shared.addHistory(item)

        Task {
            do {
                async let detailTask = InnerTubeService.shared.fetchPlayer(videoId: item.id)
                async let sbTask = ExtrasService.shared.fetchSponsorSegments(videoId: item.id)
                async let rydTask = ExtrasService.shared.fetchDislikes(videoId: item.id)

                let detail = try await detailTask
                let sb = await sbTask
                let ryd = await rydTask

                self.currentDetail = detail
                self.sponsorSegments = sb
                self.rydStats = ryd
                self.duration = detail.durationSeconds
                self.startBestStream(detail: detail)
                self.isLoading = false
            } catch {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }

    func playLocalFile(url: URL, title: String, videoId: String) {
        stop()
        dualMode = false
        audioOnly = url.pathExtension.lowercased() == "m4a"
        currentItem = VideoItem(id: videoId, title: title, channel: "Offline Download", durationText: "", viewCountText: "")
        showFullPlayer = true

        videoPlayer.isMuted = false
        videoPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
        attachTimeObserver(to: videoPlayer)
        play()
    }

    func startBestStream(detail: VideoDetail) {
        if audioOnly, let audio = detail.audioStreams.first {
            selectAudioOnly(audio: audio)
            return
        }
        if let v = detail.videoStreams.first(where: { $0.height <= 1080 }) ?? detail.videoStreams.first,
           let a = detail.audioStreams.first {
            selectDualStream(video: v, audio: a, resumeAt: 0)
        } else if let prog = detail.progressiveStreams.last {
            selectProgressive(prog: prog, resumeAt: 0)
        }
    }

    func selectQuality(label: String) {
        guard let detail = currentDetail else { return }
        let t = currentTime
        if label == "Audio Only" {
            if let a = detail.audioStreams.first {
                audioOnly = true
                selectAudioOnly(audio: a, resumeAt: t)
            }
            return
        }
        audioOnly = false
        if let v = detail.videoStreams.first(where: { $0.label == label }),
           let a = detail.audioStreams.first {
            selectDualStream(video: v, audio: a, resumeAt: t)
        } else if let p = detail.progressiveStreams.first(where: { $0.label == label }) {
            selectProgressive(prog: p, resumeAt: t)
        }
    }

    private func selectDualStream(video: StreamFormat, audio: StreamFormat, resumeAt: Double) {
        removeObserver()
        dualMode = true
        selectedQuality = video.label
        videoPlayer.isMuted = true
        videoPlayer.replaceCurrentItem(with: AVPlayerItem(url: video.url))
        audioPlayer.replaceCurrentItem(with: AVPlayerItem(url: audio.url))
        attachTimeObserver(to: audioPlayer)
        if resumeAt > 0 { seek(to: resumeAt) }
        play()
    }

    private func selectProgressive(prog: StreamFormat, resumeAt: Double) {
        removeObserver()
        dualMode = false
        selectedQuality = prog.label
        audioPlayer.replaceCurrentItem(with: nil)
        videoPlayer.isMuted = false
        videoPlayer.replaceCurrentItem(with: AVPlayerItem(url: prog.url))
        attachTimeObserver(to: videoPlayer)
        if resumeAt > 0 { seek(to: resumeAt) }
        play()
    }

    private func selectAudioOnly(audio: StreamFormat, resumeAt: Double = 0) {
        removeObserver()
        dualMode = false
        selectedQuality = "Audio Only"
        videoPlayer.replaceCurrentItem(with: nil)
        audioPlayer.replaceCurrentItem(with: AVPlayerItem(url: audio.url))
        attachTimeObserver(to: audioPlayer)
        if resumeAt > 0 { seek(to: resumeAt) }
        play()
    }

    func play() {
        isPlaying = true
        if dualMode {
            audioPlayer.playImmediately(atRate: playbackRate)
            videoPlayer.playImmediately(atRate: playbackRate)
        } else if audioOnly {
            audioPlayer.playImmediately(atRate: playbackRate)
        } else {
            videoPlayer.playImmediately(atRate: playbackRate)
        }
        updateNowPlaying()
    }

    func pause() {
        isPlaying = false
        audioPlayer.pause()
        videoPlayer.pause()
        updateNowPlaying()
    }

    func togglePlay() {
        isPlaying ? pause() : play()
    }

    func seek(to seconds: Double) {
        let cm = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        audioPlayer.seek(to: cm, toleranceBefore: .zero, toleranceAfter: .zero)
        videoPlayer.seek(to: cm, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
        updateNowPlaying()
    }

    func setRate(_ rate: Float) {
        playbackRate = rate
        if isPlaying {
            if dualMode || audioOnly { audioPlayer.rate = rate }
            if dualMode || !audioOnly { videoPlayer.rate = rate }
        }
    }

    func stop() {
        pause()
        removeObserver()
        videoPlayer.replaceCurrentItem(with: nil)
        audioPlayer.replaceCurrentItem(with: nil)
        currentDetail = nil
        currentItem = nil
        showFullPlayer = false
    }

    private func removeObserver() {
        if let obs = timeObserver {
            observedPlayer?.removeTimeObserver(obs)
            timeObserver = nil
            observedPlayer = nil
        }
    }

    private func attachTimeObserver(to master: AVPlayer) {
        observedPlayer = master
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = master.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] cmTime in
            guard let self else { return }
            Task { @MainActor in
                let sec = cmTime.seconds
                guard sec.isFinite else { return }
                self.currentTime = sec
                if let dur = master.currentItem?.duration.seconds, dur.isFinite, dur > 0 {
                    self.duration = dur
                }

                // Drift sync in dual mode
                if self.dualMode && self.isPlaying {
                    let vSec = self.videoPlayer.currentTime().seconds
                    if vSec.isFinite && abs(vSec - sec) > 0.18 {
                        self.videoPlayer.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
                    }
                }

                // SponsorBlock Auto-Skip
                if self.isPlaying {
                    for seg in self.sponsorSegments {
                        if sec >= seg.start && sec < seg.end - 0.3 && self.lastSkippedUUID != seg.id {
                            self.lastSkippedUUID = seg.id
                            self.seek(to: seg.end)
                            self.sbToast = "Skipped \(seg.category) (-\(Int(seg.end - seg.start))s)"
                            Task {
                                try? await Task.sleep(nanoseconds: 2_500_000_000)
                                self.sbToast = nil
                            }
                            break
                        }
                    }
                }
            }
        }
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentDetail?.title ?? currentItem?.title ?? "Youtube Premium",
            MPMediaItemPropertyArtist: currentDetail?.channel ?? currentItem?.channel ?? "KimRain",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? playbackRate : 0.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
