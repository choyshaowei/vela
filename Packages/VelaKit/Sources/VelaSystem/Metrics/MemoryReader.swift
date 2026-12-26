import Darwin
import VelaCore

/// Reads memory use with the same split as Activity Monitor.
public struct MemoryReader: Sendable {
    public init() {}

    public func read() async -> MemoryReading? {
        guard let total = HostInfo.sysctl("hw.memsize", initial: UInt64(0)), let pages = Self.pages() else { return nil }
        var pageSize: vm_size_t = 0
        guard host_page_size(HostInfo.port, &pageSize) == KERN_SUCCESS else { return nil }
        let swap = HostInfo.sysctl("vm.swapusage", initial: xsw_usage())
        return pages.reading(total: total, pageSize: UInt64(pageSize), swapUsed: swap?.xsu_used ?? 0)
    }

    private static func pages() -> MemoryPages? {
        var statistics = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(HostInfo.port, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return MemoryPages(
            anonymous: UInt64(statistics.internal_page_count), fileBacked: UInt64(statistics.external_page_count),
            purgeable: UInt64(statistics.purgeable_count), wired: UInt64(statistics.wire_count),
            compressor: UInt64(statistics.compressor_page_count)
        )
    }
}

struct MemoryPages: Equatable {
    var anonymous: UInt64
    var fileBacked: UInt64
    var purgeable: UInt64
    var wired: UInt64
    var compressor: UInt64

    /// Purgeable pages are anonymous, but macOS can drop them at any time, so they count as cache.
    func reading(total: UInt64, pageSize: UInt64, swapUsed: UInt64) -> MemoryReading {
        MemoryReading(
            total: total,
            app: (anonymous - min(purgeable, anonymous)) * pageSize,
            wired: wired * pageSize,
            compressed: compressor * pageSize,
            cachedFiles: (fileBacked + purgeable) * pageSize,
            swapUsed: swapUsed
        )
    }
}
