import Darwin

/// Bytes one interface has moved since it appeared.
/// The kernel rounds these down to 1 KiB for apps without an Apple entitlement.
struct InterfaceCounters: Equatable {
    var received: UInt64
    var sent: UInt64

    /// Reads one interface by index, or every interface when the index is 0.
    static func read(index: UInt32 = 0) -> [UInt32: InterfaceCounters] {
        var query = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, Int32(bitPattern: index)]
        var size = 0
        guard sysctl(&query, UInt32(query.count), nil, &size, nil, 0) == 0, size > 0 else { return [:] }
        size += 1024
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&query, UInt32(query.count), &buffer, &size, nil, 0) == 0 else { return [:] }
        return buffer.withUnsafeBytes { parse(UnsafeRawBufferPointer(rebasing: $0.prefix(size))) }
    }

    /// Walks the routing messages, which mix interface statistics with addresses of varying length.
    static func parse(_ bytes: UnsafeRawBufferPointer) -> [UInt32: InterfaceCounters] {
        var counters: [UInt32: InterfaceCounters] = [:]
        var offset = 0
        while offset + 4 <= bytes.count {
            let length = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
            guard length >= 4, offset + length <= bytes.count else { break }
            if Int32(bytes[offset + 3]) == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size {
                let header = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                counters[UInt32(header.ifm_index)] = InterfaceCounters(
                    received: header.ifm_data.ifi_ibytes, sent: header.ifm_data.ifi_obytes
                )
            }
            offset += length
        }
        return counters
    }
}

/// The counters of one interface at one moment.
struct NetworkSample {
    static let longestGap = Duration.seconds(30)

    var interface: String
    var counters: InterfaceCounters
    var time: ContinuousClock.Instant

    /// Returns zero rates whenever the two samples cannot be compared, so a reset never shows as a spike.
    func rates(since previous: NetworkSample?) -> (upload: Double, download: Double) {
        guard let previous, previous.interface == interface,
              counters.received >= previous.counters.received, counters.sent >= previous.counters.sent
        else { return (0, 0) }
        let elapsed = time - previous.time
        guard elapsed > .zero, elapsed <= Self.longestGap else { return (0, 0) }
        let seconds = elapsed / .seconds(1)
        return (
            Double(counters.sent - previous.counters.sent) / seconds,
            Double(counters.received - previous.counters.received) / seconds
        )
    }
}
