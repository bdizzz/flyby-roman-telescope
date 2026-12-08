import Foundation

public enum Network {
    /// Tiles never change, so keep recent ones on disk and reuse them without
    /// asking the server again. The cache holds up to 2 GB, dropping the oldest.
    public static let session: URLSession = {
        let config = URLSessionConfiguration.default
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        config.urlCache = URLCache(memoryCapacity: 64 << 20, diskCapacity: 2 << 30,
                                   directory: caches.appendingPathComponent("FlybyRomanTelescope"))
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.httpMaximumConnectionsPerHost = 8
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    /// For "Keep downloaded images": the saved copies replace the cache, so
    /// nothing is stored twice.
    private static let uncachedSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpMaximumConnectionsPerHost = 8
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    /// On: every download is also saved for good in `savedImagesDirectory`, so
    /// nothing downloads twice. Set before the first scene loads.
    public static var keepsImages = false

    /// Where kept images go: Application Support, which macOS doesn't clear
    /// to free space the way it does caches.
    public static var savedImagesDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FlybyRomanTelescope/Images", isDirectory: true)
    }

    private static func savedFile(for url: URL) -> URL {
        savedImagesDirectory.appendingPathComponent((url.host ?? "") + url.path)
    }

    /// A manifest or tile: from the saved copy if there is one, otherwise
    /// downloaded (and saved, when keeping images).
    public static func data(from url: URL) async throws -> Data {
        let file = savedFile(for: url)
        if let saved = try? Data(contentsOf: file) { return saved }
        let (data, response) = try await (keepsImages ? uncachedSession : session).data(from: url)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw URLError(.badServerResponse)
        }
        if keepsImages {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                     withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        return data
    }

    /// Bytes on disk in saved images.
    public static func savedImagesSize() -> Int64 {
        guard let files = FileManager.default.enumerator(at: savedImagesDirectory,
                                                         includingPropertiesForKeys: [.totalFileAllocatedSizeKey])
        else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files {
            total += Int64((try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    public static func deleteSavedImages() {
        try? FileManager.default.removeItem(at: savedImagesDirectory)
    }

    /// Empties the 2 GB cache (when switching to kept images, which replace it).
    public static func clearCache() {
        session.configuration.urlCache?.removeAllCachedResponses()
    }
}
