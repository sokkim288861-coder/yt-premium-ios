// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Services\InnerTubeService.swift
import Foundation

final class InnerTubeService {
    static let shared = InnerTubeService()
    private init() {}

    private let searchURL = URL(string: "https://www.youtube.com/youtubei/v1/search?prettyPrint=false")!
    private let playerURL = URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!

    func extractVideoID(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"^[A-Za-z0-9_-]{11}$"#, options: .regularExpression) != nil {
            return trimmed
        }
        let pattern = #"(?:v=|youtu\.be/|shorts/|embed/|live/)([A-Za-z0-9_-]{11})"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
           let range = Range(match.range(at: 1), in: trimmed) {
            return String(trimmed[range])
        }
        return nil
    }

    func search(query: String) async throws -> [VideoItem] {
        var req = URLRequest(url: searchURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")

        let body: [String: Any] = [
            "query": query,
            "context": [
                "client": [
                    "clientName": "WEB",
                    "clientVersion": "2.20250101.00.00",
                    "hl": "en",
                    "gl": "US"
                ]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }

        var items: [VideoItem] = []
        collectVideoRenderers(in: root, out: &items)
        // Deduplicate preserving order
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    private func collectVideoRenderers(in node: Any, out: inout [VideoItem]) {
        if let dict = node as? [String: Any] {
            if let vr = dict["videoRenderer"] as? [String: Any],
               let vid = vr["videoId"] as? String {
                let title = extractText(vr["title"]) ?? ""
                let channel = extractText(vr["ownerText"]) ?? extractText(vr["shortBylineText"]) ?? "Unknown"
                let dur = extractText(vr["lengthText"]) ?? ""
                let views = extractText(vr["shortViewCountText"]) ?? ""
                if !title.isEmpty {
                    out.append(VideoItem(id: vid, title: title, channel: channel, durationText: dur, viewCountText: views))
                }
            }
            for (_, v) in dict {
                collectVideoRenderers(in: v, out: &out)
            }
        } else if let arr = node as? [Any] {
            for elem in arr {
                collectVideoRenderers(in: elem, out: &out)
            }
        }
    }

    private func extractText(_ obj: Any?) -> String? {
        guard let dict = obj as? [String: Any] else { return nil }
        if let simple = dict["simpleText"] as? String { return simple }
        if let runs = dict["runs"] as? [[String: Any]] {
            return runs.compactMap { $0["text"] as? String }.joined()
        }
        return nil
    }

    func fetchPlayer(videoId: String) async throws -> VideoDetail {
        var req = URLRequest(url: playerURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip", forHTTPHeaderField: "User-Agent")

        let body: [String: Any] = [
            "videoId": videoId,
            "context": [
                "client": [
                    "clientName": "ANDROID_VR",
                    "clientVersion": "1.60.19",
                    "deviceMake": "Oculus",
                    "deviceModel": "Quest 3",
                    "osName": "Android",
                    "osVersion": "12L",
                    "hl": "en",
                    "gl": "US"
                ]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "InnerTube", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid JSON"])
        }

        let details = root["videoDetails"] as? [String: Any] ?? [:]
        let title = details["title"] as? String ?? "Untitled"
        let channel = details["author"] as? String ?? "Unknown"
        let desc = details["shortDescription"] as? String ?? ""
        let durSec = Double(details["lengthSeconds"] as? String ?? "0") ?? 0

        let sd = root["streamingData"] as? [String: Any] ?? [:]
        let rawProg = sd["formats"] as? [[String: Any]] ?? []
        let rawAdaptive = sd["adaptiveFormats"] as? [[String: Any]] ?? []

        let progStreams = rawProg.compactMap { parseFormat($0, isProgressive: true) }
        var videoByHeight: [Int: StreamFormat] = [:]
        var audioStreams: [StreamFormat] = []

        for f in rawAdaptive {
            guard let parsed = parseFormat(f, isProgressive: false) else { continue }
            if parsed.isAudioOnly {
                if parsed.mimeType.contains("mp4a") {
                    audioStreams.append(parsed)
                }
            } else if parsed.mimeType.contains("avc1") {
                // AVPlayer natively decodes H.264 (avc1) on all iPhones
                if let existing = videoByHeight[parsed.height] {
                    if parsed.itag < existing.itag { videoByHeight[parsed.height] = parsed }
                } else {
                    videoByHeight[parsed.height] = parsed
                }
            }
        }

        let sortedVideos = videoByHeight.values.sorted { $0.height > $1.height }
        audioStreams.sort { $0.itag > $1.itag }

        if sortedVideos.isEmpty && progStreams.isEmpty && audioStreams.isEmpty {
            let reason = (root["playabilityStatus"] as? [String: Any])?["reason"] as? String ?? "No playable streams found"
            throw NSError(domain: "InnerTube", code: -2, userInfo: [NSLocalizedDescriptionKey: reason])
        }

        return VideoDetail(
            id: videoId,
            title: title,
            channel: channel,
            description: desc,
            durationSeconds: durSec,
            videoStreams: sortedVideos,
            audioStreams: audioStreams,
            progressiveStreams: progStreams
        )
    }

    private func parseFormat(_ f: [String: Any], isProgressive: Bool) -> StreamFormat? {
        guard let urlStr = f["url"] as? String,
              let url = URL(string: urlStr),
              let itag = f["itag"] as? Int,
              let mime = f["mimeType"] as? String else {
            return nil
        }
        let height = f["height"] as? Int ?? 0
        let isAudio = mime.hasPrefix("audio/")
        let label = isAudio ? "Audio" : "\(height)p"
        return StreamFormat(
            id: "\(itag)",
            itag: itag,
            height: height,
            label: label,
            mimeType: mime,
            url: url,
            isAudioOnly: isAudio,
            isProgressive: isProgressive
        )
    }
}
