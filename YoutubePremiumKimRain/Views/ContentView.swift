// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Views\ContentView.swift
import SwiftUI

struct ContentView: View {
    @ObservedObject var pc = PlayerController.shared
    @State private var feed: [VideoItem] = []
    @State private var searchResults: [VideoItem] = []
    @State private var searchQuery = ""
    @State private var selectedCategory = "Home"
    @State private var isLoadingFeed = false

    private let categories = [
        ("Home", "trending music tech gaming 2026"),
        ("Trending", "trending now"),
        ("Music", "top music hits 2026 official"),
        ("Gaming", "gaming highlights 2026"),
        ("Tech", "tech review 2026")
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                // Tab 1: Home Feed
                NavigationStack {
                    VStack(spacing: 0) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(categories, id: \.0) { cat in
                                    Button {
                                        selectedCategory = cat.0
                                        Task { await loadFeed(query: cat.1) }
                                    } label: {
                                        Text(cat.0)
                                            .font(.caption.bold())
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(selectedCategory == cat.0 ? Color.white : Color.white.opacity(0.12))
                                            .foregroundColor(selectedCategory == cat.0 ? .black : .white)
                                            .cornerRadius(16)
                                    }
                                }
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 8)
                        }

                        if isLoadingFeed && feed.isEmpty {
                            Spacer()
                            ProgressView("Loading...")
                            Spacer()
                        } else {
                            ScrollView {
                                LazyVStack(spacing: 16) {
                                    ForEach(feed) { item in
                                        VideoCardRow(item: item) {
                                            pc.loadVideo(item)
                                        }
                                    }
                                }
                                .padding()
                                .padding(.bottom, pc.currentItem != nil ? 70 : 12)
                            }
                        }
                    }
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.rectangle.fill")
                                    .foregroundColor(.red)
                                Text("Youtube Premium")
                                    .font(.headline.bold())
                                Text("by KimRain")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.red.opacity(0.22))
                                    .foregroundColor(.red)
                                    .cornerRadius(5)
                            }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button {
                                pc.audioOnly.toggle()
                                if let detail = pc.currentDetail {
                                    pc.selectQuality(label: pc.audioOnly ? "Audio Only" : "1080p")
                                }
                            } label: {
                                Image(systemName: pc.audioOnly ? "headphones.circle.fill" : "headphones")
                                    .foregroundColor(pc.audioOnly ? .red : .white)
                            }
                        }
                    }
                }
                .tabItem { Label("Home", systemImage: "house.fill") }

                // Tab 2: Search
                NavigationStack {
                    VStack {
                        HStack {
                            TextField("Search YouTube or paste URL...", text: $searchQuery)
                                .textFieldStyle(.roundedBorder)
                                .submitLabel(.search)
                                .onSubmit { Task { await runSearch() } }
                            Button("Go") { Task { await runSearch() } }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                        }
                        .padding(.horizontal)

                        ScrollView {
                            LazyVStack(spacing: 16) {
                                ForEach(searchResults) { item in
                                    VideoCardRow(item: item) {
                                        pc.loadVideo(item)
                                    }
                                }
                            }
                            .padding()
                            .padding(.bottom, pc.currentItem != nil ? 70 : 12)
                        }
                    }
                    .navigationTitle("Search")
                }
                .tabItem { Label("Search", systemImage: "magnifyingglass") }

                // Tab 3: Library
                LibraryView()
                    .tabItem { Label("Library", systemImage: "books.vertical.fill") }

                // Tab 4: Downloads
                DownloadsView()
                    .tabItem { Label("Downloads", systemImage: "arrow.down.circle.fill") }
            }
            .tint(.red)

            // Persistent Mini-Player above TabBar
            if let item = pc.currentItem, !pc.showFullPlayer {
                HStack(spacing: 10) {
                    AsyncImage(url: item.thumbnailURL) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.3)
                    }
                    .frame(width: 64, height: 36)
                    .cornerRadius(4)
                    .clipped()

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.caption.bold())
                            .lineLimit(1)
                        Text(item.channel)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button { pc.togglePlay() } label: {
                        Image(systemName: pc.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                            .padding(6)
                    }
                    Button { pc.stop() } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline)
                            .padding(6)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(white: 0.14))
                .onTapGesture { pc.showFullPlayer = true }
                .padding(.bottom, 50)
            }
        }
        .fullScreenCover(isPresented: $pc.showFullPlayer) {
            PlayerView()
        }
        .preferredColorScheme(.dark)
        .task {
            if feed.isEmpty {
                await loadFeed(query: categories[0].1)
            }
        }
    }

    private func loadFeed(query: String) async {
        isLoadingFeed = true
        if let items = try? await InnerTubeService.shared.search(query: query) {
            feed = items
        }
        isLoadingFeed = false
    }

    private func runSearch() async {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        if let vid = InnerTubeService.shared.extractVideoID(from: q) {
            let item = VideoItem(id: vid, title: "Loading...", channel: "", durationText: "", viewCountText: "")
            pc.loadVideo(item)
            return
        }
        if let items = try? await InnerTubeService.shared.search(query: q) {
            searchResults = items
        }
    }
}

struct VideoCardRow: View {
    let item: VideoItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    AsyncImage(url: item.thumbnailURL) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Color.gray.opacity(0.2)
                    }
                    .aspectRatio(16 / 9, contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .cornerRadius(12)
                    .clipped()

                    if !item.durationText.isEmpty {
                        Text(item.durationText)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.82))
                            .foregroundColor(.white)
                            .cornerRadius(4)
                            .padding(8)
                    }
                }

                Text(item.title)
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(item.channel)\(item.viewCountText.isEmpty ? "" : " • \(item.viewCountText)")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .buttonStyle(.plain)
    }
}
