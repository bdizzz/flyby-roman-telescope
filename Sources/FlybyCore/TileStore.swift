import Foundation
import Metal
import MetalKit

/// Streams one image's tiles into textures, keeping the most recently drawn
/// ones and dropping the rest. Lives on the main thread.
final class TileStore {
    struct Key: Hashable {
        let level: Int
        let column: Int
        let row: Int
    }

    let dzi: DeepZoomImage
    private let loader: MTKTextureLoader
    private let session: URLSession
    private var textures: [Key: (texture: MTLTexture, lastUsed: UInt64)] = [:]
    private var inflight: Set<Key> = []
    private var failedUntil: [Key: Double] = [:]
    private var frame: UInt64 = 0
    var maxInflight = 12
    /// About 200 MB of textures with mipmaps; a 4K screen shows ~150 tiles.
    var capacity = 600

    var cachedCount: Int { textures.count }
    var inflightCount: Int { inflight.count }

    init(dzi: DeepZoomImage, device: MTLDevice, session: URLSession) {
        self.dzi = dzi
        loader = MTKTextureLoader(device: device)
        self.session = session
    }

    func beginFrame() { frame += 1 }

    func texture(_ key: Key) -> MTLTexture? {
        guard var entry = textures[key] else { return nil }
        entry.lastUsed = frame
        textures[key] = entry
        return entry.texture
    }

    func has(_ key: Key) -> Bool { textures[key] != nil }

    /// Starts loading the first of `keys` (most wanted first) that aren't here yet.
    func request(_ keys: [Key]) {
        let now = CACurrentMediaTime()
        for key in keys where inflight.count < maxInflight {
            guard textures[key] == nil, !inflight.contains(key) else { continue }
            if let until = failedUntil[key], until > now { continue }
            load(key)
        }
    }

    /// Marks tiles as still wanted so eviction keeps them.
    func touch(_ keys: [Key]) {
        for key in keys { _ = texture(key) }
    }

    private func load(_ key: Key) {
        inflight.insert(key)
        let url = dzi.tileURL(level: key.level, column: key.column, row: key.row)
        let loader = loader, session = session
        Task {
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                    throw URLError(.badServerResponse)
                }
                let texture = try await loader.newTexture(data: data, options: [
                    .SRGB: false,
                    .generateMipmaps: true,
                    .allocateMipmaps: true,
                    .textureStorageMode: MTLStorageMode.private.rawValue,
                    .textureUsage: MTLTextureUsage.shaderRead.rawValue,
                ])
                await MainActor.run { self.finish(key, texture) }
            } catch {
                await MainActor.run { self.finish(key, nil) }
            }
        }
    }

    private func finish(_ key: Key, _ texture: MTLTexture?) {
        inflight.remove(key)
        if let texture {
            textures[key] = (texture, frame)
            evictIfNeeded()
        } else {
            failedUntil[key] = CACurrentMediaTime() + 10
        }
    }

    private func evictIfNeeded() {
        guard textures.count > capacity + 100 else { return }
        let oldest = textures.sorted { $0.value.lastUsed < $1.value.lastUsed }.prefix(textures.count - capacity)
        for (key, _) in oldest { textures.removeValue(forKey: key) }
    }
}
