import Foundation
import Synchronization
import VelaCore

/// Lists the volumes that Finder shows, with the free space that Finder reports.
public struct DiskReader: Sendable {
    private let networkVolumes = NetworkVolumeRefresher()
    private let purgeableSpace = PurgeableSpaceCache()

    public init() {}

    public func read() async -> [Volume] {
        MountedVolume.all().filter(\.isUserVisible).compactMap { mount in
            guard mount.isLocal else {
                networkVolumes.refresh(mount.path)
                return mount.networkVolume
            }
            return localVolume(at: mount.path)
        }
    }

    private func localVolume(at path: String) -> Volume? {
        let url = URL(filePath: path, directoryHint: .isDirectory)
        let keys: Set<URLResourceKey> = [
            .volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeIsEjectableKey,
            .volumeIsRemovableKey, .volumeIsInternalKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity, total > 0
        else { return nil }
        let available = Int64(values.volumeAvailableCapacity ?? 0)
        return Volume(
            url: url, name: values.volumeLocalizedName ?? url.lastPathComponent, total: UInt64(total),
            free: UInt64(max(available + purgeableSpace.value(for: url, available: available), 0)),
            isEjectable: values.volumeIsEjectable == true || values.volumeIsRemovable == true
                || values.volumeIsInternal == false
        )
    }
}

/// Space that Finder counts as free because macOS can reclaim it. Asking for it takes about 5 ms and it
/// changes slowly, so it is refreshed every 30 seconds while the plain free space stays live.
final class PurgeableSpaceCache: Sendable {
    private static let lifetime = Duration.seconds(30)

    private let entries = Mutex<[String: (space: Int64, time: ContinuousClock.Instant)]>([:])

    func value(for url: URL, available: Int64) -> Int64 {
        let now = ContinuousClock.now
        if let entry = entries.withLock({ $0[url.path] }), now - entry.time < Self.lifetime { return entry.space }
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        let space = Self.space(importantUsage: values?.volumeAvailableCapacityForImportantUsage, available: available)
        entries.withLock { $0[url.path] = (space, now) }
        return space
    }

    /// macOS reports 0 for important usage on many external volumes, where only plain capacity is known.
    static func space(importantUsage: Int64?, available: Int64) -> Int64 {
        guard let importantUsage, importantUsage > 0 else { return 0 }
        return importantUsage - available
    }
}

/// One entry of the kernel mount table. Reading the table never waits for a server.
struct MountedVolume: Equatable {
    var path: String
    var flags: UInt32
    var total: UInt64
    var free: UInt64

    var isLocal: Bool { flags & UInt32(MNT_LOCAL) != 0 }

    /// The startup volume is itself a snapshot, so it is accepted before the snapshot check.
    var isUserVisible: Bool {
        if path == "/" { return true }
        let isHiddenPath = path.split(separator: "/").contains { $0.hasPrefix(".") }
        return flags & UInt32(MNT_DONTBROWSE | MNT_SNAPSHOT) == 0 && !isHiddenPath
    }

    var networkVolume: Volume? {
        guard total > 0 else { return nil }
        let url = URL(filePath: path, directoryHint: .isDirectory)
        return Volume(url: url, name: url.lastPathComponent, total: total, free: free, isEjectable: true)
    }

    static func all() -> [MountedVolume] {
        let expected = getfsstat(nil, 0, MNT_NOWAIT)
        guard expected > 0 else { return [] }
        var mounts = Array(repeating: statfs(), count: Int(expected) + 4)
        let size = Int32(mounts.count * MemoryLayout<statfs>.stride)
        let count = getfsstat(&mounts, size, MNT_NOWAIT)
        return mounts.prefix(Int(max(count, 0))).map(MountedVolume.init)
    }
}

extension MountedVolume {
    init(_ mount: statfs) {
        path = withUnsafeBytes(of: mount.f_mntonname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        flags = mount.f_flags
        total = Self.bytes(blocks: mount.f_blocks, blockSize: mount.f_bsize)
        free = Self.bytes(blocks: mount.f_bavail, blockSize: mount.f_bsize)
    }

    /// Some file systems report an unknown size as a huge number, which counts as 0 here instead of overflowing.
    static func bytes(blocks: UInt64, blockSize: UInt32) -> UInt64 {
        let (bytes, overflows) = blocks.multipliedReportingOverflow(by: UInt64(blockSize))
        return overflows ? 0 : bytes
    }
}

/// Asks servers for fresh sizes in the background, which updates the mount table for the next read.
private final class NetworkVolumeRefresher: Sendable {
    private let pending = Mutex<Set<String>>([])

    /// Allows one request per volume, so an unreachable server ties up a single thread at most.
    func refresh(_ path: String) {
        guard pending.withLock({ $0.insert(path).inserted }) else { return }
        DispatchQueue.global(qos: .utility).async {
            var ignored = statfs()
            _ = statfs(path, &ignored)
            self.pending.withLock { _ = $0.remove(path) }
        }
    }
}
