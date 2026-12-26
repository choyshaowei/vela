import Darwin
import SystemConfiguration
import VelaCore

/// Measures transfer rates from the change in interface byte counters between two reads.
public actor NetworkReader {
    /// Reads closer together than this repeat the last rates, as 1 KiB counter steps would look like bursts.
    private static let shortestGap = Duration.milliseconds(250)
    private static let offline = NetworkReading(
        interface: nil, uploadRate: 0, downloadRate: 0, totalUploaded: 0, totalDownloaded: 0
    )

    private let store = SCDynamicStoreCreate(nil, "Vela" as CFString, nil, nil)
    private var names: [String: String] = [:]
    private var previous: NetworkSample?
    private var rates = (upload: 0.0, download: 0.0)

    public init() {}

    /// Pass nil to follow the interface that carries the default route.
    public func read(interface: String?) async -> NetworkReading? {
        guard let id = interface ?? defaultInterface(), let counters = Self.counters(of: id) else {
            previous = nil
            return Self.offline
        }
        if previous?.interface != id {
            names = Self.displayNames()
        }
        update(with: NetworkSample(interface: id, counters: counters, time: .now))
        return NetworkReading(
            interface: NetworkInterface(id: id, name: names[id] ?? id),
            uploadRate: rates.upload, downloadRate: rates.download,
            totalUploaded: counters.sent, totalDownloaded: counters.received
        )
    }

    public func interfaces() async -> [NetworkInterface] {
        let counters = InterfaceCounters.read()
        return Self.hardware().filter { Self.isSelectable($0, counters: counters[if_nametoindex($0.id)]) }
            .map { NetworkInterface(id: $0.id, name: $0.name) }
    }

    /// Ports that never carried data are left out, because Apple Silicon Macs list several internal ones.
    static func isSelectable(_ interface: HardwareInterface, counters: InterfaceCounters?) -> Bool {
        guard let counters else { return false }
        if interface.type == kSCNetworkInterfaceTypeIEEE80211 as String { return true }
        if interface.type == "Bridge" { return false }
        return counters.received > 0 || counters.sent > 0
    }

    private func update(with sample: NetworkSample) {
        if let previous, previous.interface == sample.interface, sample.time - previous.time < Self.shortestGap { return }
        rates = sample.rates(since: previous)
        previous = sample
    }

    private func defaultInterface() -> String? {
        for key in ["State:/Network/Global/IPv4", "State:/Network/Global/IPv6"] {
            let state = SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any]
            if let name = state?[kSCDynamicStorePropNetPrimaryInterface as String] as? String { return name }
        }
        return nil
    }

    private static func counters(of interface: String) -> InterfaceCounters? {
        let index = if_nametoindex(interface)
        return index == 0 ? nil : InterfaceCounters.read(index: index)[index]
    }

    private static func displayNames() -> [String: String] {
        Dictionary(hardware().map { ($0.id, $0.name) }) { first, _ in first }
    }

    private static func hardware() -> [HardwareInterface] {
        let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? []
        return interfaces.compactMap { interface in
            guard let id = SCNetworkInterfaceGetBSDName(interface) as String? else { return nil }
            return HardwareInterface(
                id: id, name: SCNetworkInterfaceGetLocalizedDisplayName(interface) as String? ?? id,
                type: SCNetworkInterfaceGetInterfaceType(interface) as String? ?? ""
            )
        }
    }
}

struct HardwareInterface: Equatable {
    var id: String
    var name: String
    var type: String
}
