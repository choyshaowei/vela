import Foundation
import VelaCore

/// Reads the real Mac through one reader per area.
public struct LiveSystem: SystemSource {
    private let cpuReader = CPUReader()
    private let gpuReader = GPUReader()
    private let neuralEngineReader = NeuralEngineReader()
    private let memoryReader = MemoryReader()
    private let networkReader = NetworkReader()
    private let diskReader = DiskReader()
    private let batteryReader = BatteryReader()
    private let batteryHealthReader = BatteryHealthReader()
    private let sensorReader = SensorReader()
    private let bluetoothReader = BluetoothReader()
    private let processMonitor = ProcessMonitor()

    public init() {}

    public func cpu() async -> CPUReading? { await cpuReader.read() }
    public func gpu() async -> GPUReading? { await gpuReader.read() }
    public func neuralEngine() async -> NeuralEngineReading? { await neuralEngineReader.read() }
    public func memory() async -> MemoryReading? { await memoryReader.read() }
    public func network(interface: String?) async -> NetworkReading? { await networkReader.read(interface: interface) }
    public func networkInterfaces() async -> [NetworkInterface] { await networkReader.interfaces() }
    public func volumes() async -> [Volume] { await diskReader.read() }
    public func sensors() async -> SensorReading? { await sensorReader.read() }
    public func bluetoothDevices() async -> [BluetoothDevice] { await bluetoothReader.read() }

    public func battery() async -> BatteryReading? {
        guard var reading = await batteryReader.read() else { return nil }
        if let health = await batteryHealthReader.current() { reading.apply(health) }
        return reading
    }

    public func topProcesses(
        by component: Component, limit: Int, interval: Duration
    ) -> AsyncStream<[ProcessReading]> {
        processMonitor.stream(by: component, limit: limit, interval: interval)
    }
}
