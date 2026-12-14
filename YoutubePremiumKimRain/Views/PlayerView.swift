// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Views\PlayerView.swift
import AVFoundation
import SwiftUI

struct AVPlayerSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let v = PlayerUIView()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        return v
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerUIView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

struct PlayerView: View {
    @ObservedObject var pc = PlayerController.shared
    @ObservedObject var lib = LibraryStore.shared
    @ObservedObject var dl = DownloadManager.shared
    @State private var isDragging = false
    @State private var dragValue: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            // Top bar with minimize button
            HStack {
                Button {
                    pc.showFullPlayer = false
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.title3.bold())
                        .padding(8)
                }
                Spacer()
                Text("Youtube Premium by KimRain")
                    .font(.caption.bold())
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    pc.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.bold())
                        .padding(8)
                }
            }
            .padding(.horizontal, 12)
            .background(Color.black)

            // Video Surface
            ZStack {
                Color.black
                if pc.audioOnly {
                    VStack(spacing: 12) {
                        AsyncImage(url: pc.currentItem?.thumbnailURL) { img in
                            img.resizable().scaledToFit()
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                        .frame(maxHeight: 150)
                        .cornerRadius(10)
                        Text("Background Audio-Only Mode")
                            .font(.caption.bold())
                            .foregroundColor(.pink)
                    }
                } else {
                    AVPlayerSurface(player: pc.videoPlayer)
                }

                if pc.isLoading {
                    ProgressView("Loading ad-free stream...")
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(10)
                }

                if let toast = pc.sbToast {
                    VStack {
                        HStack {
                            Spacer()
                            Text("🛡️ \(toast)")
                                .font(.caption.bold())
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.green)
                                .cornerRadius(8)
                        }
                        Spacer()
                    }
                    .padding(10)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)
            .onTapGesture { pc.togglePlay() }

            // Controls & Seekbar
            VStack(spacing: 8) {
                Slider(
                    value: Binding(
                        get: { isDragging ? dragValue : pc.currentTime },
                        set: { val in
                            isDragging = true
                            dragValue = val
                        }
                    ),
                    in: 0...max(1, pc.duration),
                    onEditingChanged: { editing in
                        if !editing {
                            pc.seek(to: dragValue)
                            isDragging = false
                        }
                    }
                )
                .tint(.red)

                HStack {
                    Text(formatTime(pc.currentTime))
                    Spacer()
                    Text(formatTime(pc.duration))
                }
                .font(.caption2.monospacedDigit())
                .foregroundColor(.secondary)

                HStack(spacing: 22) {
                    Button { pc.seek(to: pc.currentTime - 10) } label: {
                        Image(systemName: "gobackward.10").font(.title3)
                    }
                    Button { pc.togglePlay() } label: {
                        Image(systemName: pc.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.white)
                    }
                    Button { pc.seek(to: pc.currentTime + 10) } label: {
                        Image(systemName: "goforward.10").font(.title3)
                    }

                    Spacer()

                    Menu(pc.selectedQuality) {
                        if let detail = pc.currentDetail {
                            ForEach(detail.videoStreams) { s in
                                Button(s.label) { pc.selectQuality(label: s.label) }
                            }
                            if detail.videoStreams.isEmpty {
                                ForEach(detail.progressiveStreams) { s in
                                    Button(s.label) { pc.selectQuality(label: s.label) }
                                }
                            }
                        }
                        Button("Audio Only") { pc.selectQuality(label: "Audio Only") }
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14))
                    .cornerRadius(8)

                    Menu("\(String(format: "%.2g", pc.playbackRate))x") {
                        ForEach([Float(0.5), 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { r in
                            Button("\(String(format: "%.2g", r))x") { pc.setRate(r) }
                        }
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14))
                    .cornerRadius(8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(white: 0.1))

            if let err = pc.errorMessage {
                Text("Error: \(err)")
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(8)
            }

            // Video Info + Actions
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(pc.currentDetail?.title ?? pc.currentItem?.title ?? "")
                        .font(.headline)
                    Text(pc.currentDetail?.channel ?? pc.currentItem?.channel ?? "")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            if let item = pc.currentItem {
                                ActionChip(
                                    icon: lib.isLiked(item.id) ? "hand.thumbsup.fill" : "hand.thumbsup",
                                    label: "\(formatNum(pc.rydStats.likes)) | 👎 \(formatNum(pc.rydStats.dislikes))"
                                ) {
                                    lib.toggleLiked(item)
                                }

                                ActionChip(
                                    icon: lib.isWatchLater(item.id) ? "checkmark" : "clock",
                                    label: lib.isWatchLater(item.id) ? "Saved" : "Watch Later"
                                ) {
                                    lib.toggleWatchLater(item)
                                }
                            }

                            if let detail = pc.currentDetail {
                                if let prog = detail.progressiveStreams.last ?? detail.videoStreams.first {
                                    ActionChip(icon: "arrow.down.circle", label: "Save MP4") {
                                        dl.startDownload(videoId: detail.id, title: detail.title, url: prog.url, isAudio: false)
                                    }
                                }
                                if let audio = detail.audioStreams.first {
                                    ActionChip(icon: "music.note", label: "Save Audio") {
                                        dl.startDownload(videoId: detail.id, title: detail.title, url: audio.url, isAudio: true)
                                    }
                                }
                            }
                        }
                    }

                    if !pc.sponsorSegments.isEmpty {
                        Text("🛡️ SponsorBlock: \(pc.sponsorSegments.count) segment(s) auto-skipped")
                            .font(.caption)
                            .foregroundColor(.green)
                    }

                    if let desc = pc.currentDetail?.description, !desc.isEmpty {
                        Text(desc)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.white.opacity(0.06))
                            .cornerRadius(10)
                    }
                }
                .padding(16)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func formatTime(_ sec: Double) -> String {
        let s = max(0, Int(sec))
        let h = s / 3600
        let m = (s % 3600) / 60
        let rem = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, rem) : String(format: "%d:%02d", m, rem)
    }

    private func formatNum(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
        if n >= 1_000 { return String(format: "%.1fK", Double(n) / 1_000) }
        return "\(n)"
    }
}

struct ActionChip: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(label, systemImage: icon)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.12))
                .foregroundColor(.white)
                .cornerRadius(18)
        }
    }
}
