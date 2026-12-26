import Darwin
import SystemConfiguration
import Testing
@testable import VelaSystem

struct NetworkSampleTests {
    private let start = ContinuousClock.now

    private func sample(_ interface: String = "en0", received: UInt64, sent: UInt64, after seconds: Double) -> NetworkSample {
        NetworkSample(
            interface: interface, counters: InterfaceCounters(received: received, sent: sent),
            time: start + .seconds(seconds)
        )
    }

    @Test func ratesUseElapsedTime() {
        let rates = sample(received: 5_000, sent: 1_500, after: 2).rates(since: sample(received: 1_000, sent: 500, after: 0))
        #expect(rates.download == 2_000)
        #expect(rates.upload == 500)
    }

    @Test func largeCountersKeepTheirPrecision() {
        let base = UInt64(UInt32.max) * 1_000
        let rates = sample(received: base + 10, sent: base, after: 1).rates(since: sample(received: base, sent: base, after: 0))
        #expect(rates.download == 10)
        #expect(rates.upload == 0)
    }

    @Test func incomparableSamplesGiveZero() {
        let current = sample(received: 9_000, sent: 9_000, after: 1)
        let earlier: [NetworkSample?] = [
            nil,
            sample("en7", received: 0, sent: 0, after: 0),
            sample(received: 9_001, sent: 0, after: 0),
            sample(received: 0, sent: 9_001, after: 0),
            sample(received: 0, sent: 0, after: -3_600),
            sample(received: 0, sent: 0, after: 1),
        ]
        for previous in earlier {
            #expect(current.rates(since: previous) == (0, 0))
        }
    }

    @Test func parserSkipsOtherMessages() {
        var statistics = if_msghdr2()
        statistics.ifm_msglen = UInt16(MemoryLayout<if_msghdr2>.size)
        statistics.ifm_type = UInt8(RTM_IFINFO2)
        statistics.ifm_index = 14
        statistics.ifm_data.ifi_ibytes = 5_000_000_000
        statistics.ifm_data.ifi_obytes = 42
        let address: [UInt8] = [6, 0, 5, UInt8(RTM_NEWADDR), 0, 0]
        let bytes = address + withUnsafeBytes(of: statistics) { Array($0) }
        let expected: [UInt32: InterfaceCounters] = [14: InterfaceCounters(received: 5_000_000_000, sent: 42)]
        #expect(bytes.withUnsafeBytes(InterfaceCounters.parse) == expected)
        #expect(bytes.dropLast().withUnsafeBytes(InterfaceCounters.parse).isEmpty)
        #expect([UInt8](repeating: 0, count: 32).withUnsafeBytes(InterfaceCounters.parse).isEmpty)
    }

    @Test func unusedPortsAndBridgesAreNotSelectable() {
        let unused = InterfaceCounters(received: 0, sent: 0)
        let used = InterfaceCounters(received: 1_024, sent: 0)
        let wifi = HardwareInterface(id: "en0", name: "Wi-Fi", type: kSCNetworkInterfaceTypeIEEE80211 as String)
        let ethernet = HardwareInterface(id: "en4", name: "Ethernet", type: kSCNetworkInterfaceTypeEthernet as String)
        let bridge = HardwareInterface(id: "bridge0", name: "Bridge", type: "Bridge")
        #expect(NetworkReader.isSelectable(wifi, counters: unused))
        #expect(!NetworkReader.isSelectable(wifi, counters: nil))
        #expect(NetworkReader.isSelectable(ethernet, counters: used))
        #expect(!NetworkReader.isSelectable(ethernet, counters: unused))
        #expect(!NetworkReader.isSelectable(bridge, counters: used))
    }

    @Test func missingInterfaceReadsAsOffline() async throws {
        let reading = try #require(await NetworkReader().read(interface: "missing0"))
        #expect(reading.interface == nil)
        #expect(reading.uploadRate == 0)
        #expect(reading.downloadRate == 0)
    }
}
