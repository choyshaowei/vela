import Foundation

/// Reads the state of the Mac. Every method returns nil or an empty list when a value is unavailable,
/// so an unsupported chip or macOS version hides one value instead of failing.
public protocol SystemSource: Sendable {
    func cpu() async -> CPUReading?
    func gpu() async -> GPUReading?
    func neuralEngine() async -> NeuralEngineReading?
    func memory() async -> MemoryReading?
    /// Pass nil to follow the interface that carries the default route.
    func network(interface: String?) async -> NetworkReading?
    func networkInterfaces() async -> [NetworkInterface]
    func volumes() async -> [Volume]
    func battery() async -> BatteryReading?
    func sensors() async -> SensorReading?
    func bluetoothDevices() async -> [BluetoothDevice]
    /// Streams the busiest processes until the consumer stops iterating.
    func topProcesses(by component: Component, limit: Int, interval: Duration) -> AsyncStream<[ProcessReading]>
}
