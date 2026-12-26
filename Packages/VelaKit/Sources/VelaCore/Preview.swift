import Foundation

extension SystemStore {
    /// A store filled with realistic values, for previews, tests and screenshots.
    public static var preview: SystemStore {
        let store = SystemStore()
        store.cpu = CPUReading(
            system: 0.08, user: 0.21, nice: 0.01,
            perCore: [0.42, 0.38, 0.31, 0.29, 0.55, 0.48, 0.22, 0.18, 0.12, 0.09, 0.31, 0.27, 0.05, 0.03],
            loadAverages: [3.42, 3.11, 2.87]
        )
        store.gpu = GPUReading(name: "Apple M3 Max", coreCount: 30, usage: 0.37, renderer: 0.31, tiler: 0.12, power: 6.8)
        store.neuralEngine = NeuralEngineReading(coreCount: 16, usage: 0.24, isPowered: true)
        store.memory = MemoryReading(
            total: 38_654_705_664, app: 14_200_000_000, wired: 3_900_000_000, compressed: 2_100_000_000,
            cachedFiles: 9_800_000_000, swapUsed: 512_000_000
        )
        store.networkInterfaces = [
            NetworkInterface(id: "en0", name: "Wi-Fi"), NetworkInterface(id: "en7", name: "Thunderbolt Ethernet"),
        ]
        store.network = NetworkReading(
            interface: store.networkInterfaces[0], uploadRate: 84_000, downloadRate: 2_460_000,
            totalUploaded: 1_240_000_000, totalDownloaded: 18_700_000_000
        )
        store.volumes = [
            Volume(url: URL(filePath: "/"), name: "Macintosh HD", total: 994_662_584_320, free: 312_400_000_000, isEjectable: false),
            Volume(url: URL(filePath: "/Volumes/Backup"), name: "Backup", total: 2_000_398_934_016, free: 1_204_000_000_000, isEjectable: true),
        ]
        store.battery = BatteryReading(
            charge: 0.82, isCharging: false, isPluggedIn: false, minutesToEmpty: 432,
            currentCapacity: 6_630, maxCapacity: 8_090, designCapacity: 8_579, cycleCount: 112, condition: .normal
        )
        store.sensors = SensorReading(
            cpuTemperature: 52, gpuTemperature: 44, memoryTemperature: 39, systemPower: 18.4,
            fans: [
                FanReading(id: 0, speed: 1_840, minimum: 1_350, maximum: 5_349),
                FanReading(id: 1, speed: 1_975, minimum: 1_458, maximum: 5_777),
            ]
        )
        store.bluetoothDevices = [
            BluetoothDevice(id: "00:00:00:00:00:01", name: "AirPods Pro", batteries: [.left: 0.9, .right: 0.85, .chargingCase: 0.6]),
            BluetoothDevice(id: "00:00:00:00:00:02", name: "Magic Trackpad", batteries: [.main: 0.71]),
        ]
        store.topProcesses = [
            .cpu: [
                ProcessReading(pid: 501, name: "Xcode", usage: .cpu(0.84)),
                ProcessReading(pid: 502, name: "WindowServer", usage: .cpu(0.31)),
                ProcessReading(pid: 503, name: "Safari", usage: .cpu(0.12)),
            ],
            .memory: [
                ProcessReading(pid: 501, name: "Xcode", usage: .memory(bytes: 4_300_000_000)),
                ProcessReading(pid: 503, name: "Safari", usage: .memory(bytes: 1_900_000_000)),
            ],
            .network: [
                ProcessReading(pid: 503, name: "Safari", usage: .network(upload: 42_000, download: 1_900_000)),
            ],
        ]
        for step in 0..<SystemStore.historyLimit {
            let wave = (sin(Double(step) / 5) + 1) / 2
            store.record(0.15 + 0.35 * wave, for: .cpu)
            store.record(0.2 + 0.25 * (1 - wave), for: .gpu)
            store.record(0.24 * wave * wave, for: .neuralEngine)
            store.record(0.5 + 0.04 * wave, for: .memory)
            store.record(400_000 + 2_600_000 * wave * wave, for: .network)
        }
        return store
    }
}
