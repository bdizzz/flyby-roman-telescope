import Foundation

public enum Network {
    /// Tiles never change, so keep them on disk and reuse them without asking
    /// the server again: replays and the second time round cost nothing.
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
}
