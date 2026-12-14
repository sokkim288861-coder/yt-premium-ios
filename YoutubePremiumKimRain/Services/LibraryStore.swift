// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Services\LibraryStore.swift
import Foundation

@MainActor
final class LibraryStore: ObservableObject {
    static let shared = LibraryStore()

    @Published var history: [VideoItem] = []
    @Published var liked: [VideoItem] = []
    @Published var watchLater: [VideoItem] = []

    private let key = "yt_kimrain_library_v1"

    private struct Snapshot: Codable {
        var history: [VideoItem]
        var liked: [VideoItem]
        var watchLater: [VideoItem]
    }

    private init() {
        load()
    }

    func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        history = snap.history
        liked = snap.liked
        watchLater = snap.watchLater
    }

    private func save() {
        let snap = Snapshot(history: history, liked: liked, watchLater: watchLater)
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func addHistory(_ item: VideoItem) {
        history.removeAll { $0.id == item.id }
        history.insert(item, at: 0)
        if history.count > 100 { history = Array(history.prefix(100)) }
        save()
    }

    func toggleLiked(_ item: VideoItem) {
        if liked.contains(where: { $0.id == item.id }) {
            liked.removeAll { $0.id == item.id }
        } else {
            liked.insert(item, at: 0)
        }
        save()
    }

    func toggleWatchLater(_ item: VideoItem) {
        if watchLater.contains(where: { $0.id == item.id }) {
            watchLater.removeAll { $0.id == item.id }
        } else {
            watchLater.insert(item, at: 0)
        }
        save()
    }

    func isLiked(_ id: String) -> Bool { liked.contains { $0.id == id } }
    func isWatchLater(_ id: String) -> Bool { watchLater.contains { $0.id == id } }
}
