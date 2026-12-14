// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Views\DownloadsView.swift
import SwiftUI

struct DownloadsView: View {
    @ObservedObject var dl = DownloadManager.shared
    @ObservedObject var pc = PlayerController.shared

    var body: some View {
        NavigationStack {
            Group {
                if dl.items.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("No offline downloads")
                            .foregroundColor(.secondary)
                    }
                } else {
                    List {
                        ForEach(dl.items) { item in
                            HStack {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                        .lineLimit(2)
                                    if item.status == "downloading" {
                                        ProgressView(value: item.progress)
                                            .tint(.red)
                                    }
                                    Text("\(item.isAudio ? "Audio" : "Video") • \(item.status.capitalized) (\(Int(item.progress * 100))%)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if item.status == "completed", let local = dl.localURL(for: item) {
                                    Button {
                                        pc.playLocalFile(url: local, title: item.title, videoId: item.videoId)
                                    } label: {
                                        Image(systemName: "play.fill")
                                            .padding(8)
                                            .background(Color.red)
                                            .foregroundColor(.white)
                                            .clipShape(Circle())
                                    }
                                }
                            }
                        }
                        .onDelete { idxSet in
                            for idx in idxSet {
                                dl.deleteItem(dl.items[idx])
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Offline Downloads")
        }
    }
}
