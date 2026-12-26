import VelaCore

/// Realistic values for the widget gallery, placeholders and previews.
enum SampleData {
    static let cpu = CPUReading(
        system: 0.08, user: 0.21, nice: 0.01,
        perCore: [0.42, 0.38, 0.31, 0.29, 0.55, 0.48, 0.22, 0.18, 0.12, 0.09],
        loadAverages: [3.42, 3.11, 2.87]
    )

    static let memory = MemoryReading(
        total: 25_769_803_776, app: 9_200_000_000, wired: 2_900_000_000, compressed: 2_100_000_000,
        cachedFiles: 6_800_000_000, swapUsed: 512_000_000
    )

    static let battery = BatteryReading(
        charge: 0.82, isCharging: false, isPluggedIn: false, minutesToEmpty: 432,
        currentCapacity: 6_630, maxCapacity: 8_090, designCapacity: 8_579, cycleCount: 112, condition: .normal
    )

    static let chargingBattery = BatteryReading(
        charge: 0.16, isCharging: true, isPluggedIn: true, minutesToFull: 74,
        currentCapacity: 1_290, maxCapacity: 8_090, designCapacity: 8_579, cycleCount: 112, condition: .normal
    )

    static let network = NetworkReading(
        interface: NetworkInterface(id: "en0", name: "Wi-Fi"), uploadRate: 84_000, downloadRate: 2_460_000,
        totalUploaded: 1_240_000_000, totalDownloaded: 18_700_000_000
    )
}
