// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Views\LibraryView.swift
import SwiftUI

struct LibraryView: View {
    @ObservedObject var lib = LibraryStore.shared
    @ObservedObject var pc = PlayerController.shared
    @State private var section = 0

    var items: [VideoItem] {
        switch section {
        case 0: return lib.history
        case 1: return lib.liked
        default: return lib.watchLater
        }
    }

    var body: some View {
        NavigationStack {
            VStack {
                Picker("List", selection: $section) {
                    Text("History").tag(0)
                    Text("Liked").tag(1)
                    Text("Watch Later").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if items.isEmpty {
                    Spacer()
                    Text("No videos yet")
                        .foregroundColor(.secondary)
                    Spacer()
                } else {
                    List(items) { item in
                        Button {
                            pc.loadVideo(item)
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: item.thumbnailURL) { img in
                                    img.resizable().scaledToFill()
                                } placeholder: {
                                    Color.gray.opacity(0.2)
                                }
                                .frame(width: 112, height: 63)
                                .cornerRadius(8)
                                .clipped()

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .font(.subheadline.bold())
                                        .lineLimit(2)
                                    Text(item.channel)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Library")
        }
    }
}
