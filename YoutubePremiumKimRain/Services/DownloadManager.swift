// C:\Users\RCT Build\.gemini\antigravity\scratch\yt_premium_ios\YoutubePremiumKimRain\Services\DownloadManager.swift
import Foundation

@MainActor
final class DownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = DownloadManager()

    @Published var items: [DownloadItem] = []

    private var tasks: [Int: String] = [:] // taskIdentifier -> DownloadItem.id
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        return URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }()

    private let metaKey = "yt_kimrain_downloads_v1"

    var downloadsDir: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    override private init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: metaKey),
           let saved = try? JSONDecoder().decode([DownloadItem].self, from: data) {
            items = saved
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: metaKey)
        }
    }

    func startDownload(videoId: String, title: String, url: URL, isAudio: Bool) {
        let id = UUID().uuidString
        let ext = isAudio ? "m4a" : "mp4"
        let safeName = "\(videoId)_\(Int(Date().timeIntervalSince1970)).\(ext)"
        let item = DownloadItem(id: id, videoId: videoId, title: title, isAudio: isAudio, progress: 0, status: "downloading", localFilename: safeName)
        items.insert(item, at: 0)
        save()

        let task = session.downloadTask(with: url)
        tasks[task.taskIdentifier] = id
        task.resume()
    }

    func localURL(for item: DownloadItem) -> URL? {
        guard let name = item.localFilename else { return nil }
        let url = downloadsDir.appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func deleteItem(_ item: DownloadItem) {
        if let url = localURL(for: item) {
            try? FileManager.default.removeItem(at: url)
        }
        items.removeAll { $0.id == item.id }
        save()
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let pct = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        let tid = downloadTask.taskIdentifier
        Task { @MainActor in
            guard let id = tasks[tid], let idx = items.firstIndex(where: { $0.id == id }) else { return }
            items[idx].progress = pct
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let tid = downloadTask.taskIdentifier
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.copyItem(at: location, to: tempCopy)

        Task { @MainActor in
            guard let id = tasks.removeValue(forKey: tid),
                  let idx = items.firstIndex(where: { $0.id == id }),
                  let name = items[idx].localFilename else { return }
            let dest = downloadsDir.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: dest)
            do {
                try FileManager.default.moveItem(at: tempCopy, to: dest)
                items[idx].progress = 1.0
                items[idx].status = "completed"
            } catch {
                items[idx].status = "failed"
            }
            save()
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard error != nil else { return }
        let tid = task.taskIdentifier
        Task { @MainActor in
            guard let id = tasks.removeValue(forKey: tid),
                  let idx = items.firstIndex(where: { $0.id == id }) else { return }
            items[idx].status = "failed"
            save()
        }
    }
}
