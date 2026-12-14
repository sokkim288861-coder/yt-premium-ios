// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Services\ExtrasService.swift
import Foundation

final class ExtrasService {
    static let shared = ExtrasService()
    private init() {}

    func fetchSponsorSegments(videoId: String) async -> [SponsorSegment] {
        let cats = "[\"sponsor\",\"selfpromo\",\"intro\",\"outro\",\"interaction\"]"
        guard let encodedCats = cats.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://sponsor.ajay.app/api/skipSegments?videoID=\(videoId)&categories=\(encodedCats)") else {
            return []
        }
        do {
            let (data, resp) = try await URLSession.shared.data(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                return []
            }
            return arr.compactMap { item in
                guard let seg = item["segment"] as? [Double], seg.count == 2,
                      let cat = item["category"] as? String,
                      let uuid = item["UUID"] as? String else { return nil }
                return SponsorSegment(id: uuid, category: cat, start: seg[0], end: seg[1])
            }
        } catch {
            return []
        }
    }

    func fetchDislikes(videoId: String) async -> RYDStats {
        guard let url = URL(string: "https://returnyoutubedislikeapi.com/votes?videoId=\(videoId)") else {
            return RYDStats(likes: 0, dislikes: 0)
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                return RYDStats(likes: dict["likes"] as? Int ?? 0, dislikes: dict["dislikes"] as? Int ?? 0)
            }
        } catch {}
        return RYDStats(likes: 0, dislikes: 0)
    }
}
