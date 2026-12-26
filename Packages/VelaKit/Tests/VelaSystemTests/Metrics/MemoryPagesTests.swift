import Testing
@testable import VelaSystem

struct MemoryPagesTests {
    @Test func splitsPagesLikeActivityMonitor() {
        let pages = MemoryPages(anonymous: 100, fileBacked: 40, purgeable: 10, wired: 20, compressor: 5)
        let reading = pages.reading(total: 200 * 16_384, pageSize: 16_384, swapUsed: 7)
        #expect(reading.app == 90 * 16_384)
        #expect(reading.cachedFiles == 50 * 16_384)
        #expect(reading.wired == 20 * 16_384)
        #expect(reading.compressed == 5 * 16_384)
        #expect(reading.used == 115 * 16_384)
        #expect(reading.swapUsed == 7)
    }

    @Test func morePurgeableThanAnonymousDoesNotUnderflow() {
        let pages = MemoryPages(anonymous: 5, fileBacked: 0, purgeable: 9, wired: 0, compressor: 0)
        #expect(pages.reading(total: 0, pageSize: 16_384, swapUsed: 0).app == 0)
    }
}
