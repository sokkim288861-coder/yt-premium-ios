// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Models\VideoModels.swift
import Foundation

struct VideoItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let channel: String
    let durationText: String
    let viewCountText: String
    var thumbnailURL: URL? {
        URL(string: "https://i.ytimg.com/vi/\(id)/hqdefault.jpg")
    }
}

struct StreamFormat: Identifiable, Hashable {
    let id: String
    let itag: Int
    let height: Int
    let label: String
    let mimeType: String
    let url: URL
    let isAudioOnly: Bool
    let isProgressive: Bool
}

struct VideoDetail {
    let id: String
    let title: String
    let channel: String
    let description: String
    let durationSeconds: Double
    let videoStreams: [StreamFormat]
    let audioStreams: [StreamFormat]
    let progressiveStreams: [StreamFormat]
}

struct SponsorSegment: Identifiable {
    let id: String
    let category: String
    let start: Double
    let end: Double
}

struct RYDStats {
    let likes: Int
    let dislikes: Int
}

struct DownloadItem: Identifiable, Codable {
    let id: String
    let videoId: String
    let title: String
    let isAudio: Bool
    var progress: Double
    var status: String // downloading, completed, failed
    var localFilename: String?
}
