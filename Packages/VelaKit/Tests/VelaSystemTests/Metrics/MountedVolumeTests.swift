import Darwin
import Testing
@testable import VelaSystem

struct MountedVolumeTests {
    private func mount(_ path: String, _ flags: Int32 = MNT_LOCAL, total: UInt64 = 100) -> MountedVolume {
        MountedVolume(path: path, flags: UInt32(flags), total: total, free: 40)
    }

    @Test func hiddenSystemAndSnapshotVolumesAreSkipped() {
        #expect(mount("/", MNT_LOCAL | MNT_SNAPSHOT).isUserVisible)
        #expect(mount("/Volumes/Backup").isUserVisible)
        #expect(!mount("/System/Volumes/Data", MNT_LOCAL | MNT_DONTBROWSE).isUserVisible)
        #expect(!mount("/Volumes/Backup/2026", MNT_LOCAL | MNT_SNAPSHOT).isUserVisible)
        #expect(!mount("/Volumes/.timemachine/Backup").isUserVisible)
    }

    @Test func networkVolumesUseTheMountTable() throws {
        let share = mount("/Volumes/Team share", 0)
        #expect(!share.isLocal)
        let volume = try #require(share.networkVolume)
        #expect(volume.id == "/Volumes/Team share")
        #expect(volume.name == "Team share")
        #expect(volume.used == 60)
        #expect(mount("/Volumes/Empty", 0, total: 0).networkVolume == nil)
    }

    @Test func purgeableSpaceIsZeroWhenUnreported() {
        #expect(PurgeableSpaceCache.space(importantUsage: 500, available: 300) == 200)
        #expect(PurgeableSpaceCache.space(importantUsage: 0, available: 300) == 0)
        #expect(PurgeableSpaceCache.space(importantUsage: nil, available: 300) == 0)
    }

    @Test func startupVolumeIsTheRoot() async throws {
        let volumes = await DiskReader().read()
        let startup = try #require(volumes.first { $0.id == "/" })
        #expect(startup.total > 0)
        #expect(startup.free <= startup.total)
    }

    @Test func treatsImpossibleSizesAsUnknown() {
        #expect(MountedVolume.bytes(blocks: .max, blockSize: 4096) == 0)
        #expect(MountedVolume.bytes(blocks: 10, blockSize: 4096) == 40960)
    }
}
