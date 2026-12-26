import Foundation
import Observation

/// The latest readings, for the UI to observe. `Sampler` is the only writer in the running app.
@MainActor
@Observable
public final class SystemStore {
    public static let historyLimit = 60

    public var cpu: CPUReading?
    public var gpu: GPUReading?
    public var neuralEngine: NeuralEngineReading?
    public var memory: MemoryReading?
    public var network: NetworkReading?
    public var networkInterfaces: [NetworkInterface] = []
    public var volumes: [Volume] = []
    public var battery: BatteryReading?
    public var sensors: SensorReading?
    public var bluetoothDevices: [BluetoothDevice] = []
    public var topProcesses: [Component: [ProcessReading]] = [:]

    /// Recent values, oldest first. Network is total bytes per second; the others are fractions.
    public private(set) var history: [Component: [Double]] = [:]

    /// Components read at least once, which tells a value that is still loading from one this Mac doesn't have.
    /// Temperatures, power and fans are read together and count as `fan`.
    public private(set) var checked: Set<Component> = []

    public init() {}

    public func markChecked(_ component: Component) {
        if !checked.contains(component) { checked.insert(component) }
    }

    public func record(_ value: Double, for component: Component) {
        history[component, default: []].append(value)
        if history[component, default: []].count > Self.historyLimit {
            history[component]?.removeFirst()
        }
    }

    /// Whether this Mac has the hardware. Desktops have no battery and some laptops have no fan.
    public func isAvailable(_ component: Component) -> Bool {
        switch component {
        case .battery: battery != nil
        case .fan: sensors?.fans.isEmpty == false
        default: true
        }
    }

    public func selectedVolume(_ path: String?) -> Volume? {
        volumes.first { $0.id == path ?? "/" } ?? volumes.first { $0.id == "/" } ?? volumes.first
    }
}
