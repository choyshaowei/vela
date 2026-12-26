import Foundation

/// A part of the Mac that Vela can monitor.
public enum Component: String, Codable, CaseIterable, Identifiable, Sendable {
    case cpu, gpu, memory, network, neuralEngine, disk, battery, fan, bluetooth

    public var id: String { rawValue }

    /// Bluetooth is shown only in the panel, because it has no single value to put in the menu bar.
    public static let menuBarCases: [Component] = allCases.filter { $0 != .bluetooth }

    public var title: LocalizedStringResource {
        switch self {
        case .cpu: "CPU"
        case .gpu: "GPU"
        case .memory: "Memory"
        case .network: "Network"
        case .neuralEngine: "Neural Engine"
        case .disk: "Disk"
        case .battery: "Battery"
        case .fan: "Fan"
        case .bluetooth: "Bluetooth"
        }
    }

    public var symbolName: String {
        switch self {
        case .cpu: "cpu"
        case .gpu: "cube.transparent"
        case .memory: "memorychip"
        case .network: "arrow.up.arrow.down"
        case .neuralEngine: "brain"
        case .disk: "internaldrive"
        case .battery: "battery.100percent"
        case .fan: "fan"
        case .bluetooth: "dot.radiowaves.left.and.right"
        }
    }

    public var supportsGraph: Bool {
        switch self {
        case .cpu, .gpu, .memory, .network, .neuralEngine: true
        case .disk, .battery, .fan, .bluetooth: false
        }
    }

    public var fields: [MetricField] {
        MetricField.allCases.filter { $0.component == self }
    }

    public var defaultFields: [MetricField] {
        switch self {
        case .cpu: [.cpuUsage, .cpuTemperature]
        case .gpu: [.gpuUsage]
        case .memory: [.memoryUsage]
        case .network: [.networkUpload, .networkDownload]
        case .neuralEngine: [.neuralEngineUsage]
        case .disk: [.diskFree]
        case .battery: [.batteryPercentage]
        case .fan: [.fanAverage]
        case .bluetooth: []
        }
    }
}

/// One value that can appear as text in the menu bar.
public enum MetricField: String, Codable, CaseIterable, Identifiable, Sendable {
    case cpuUsage, cpuTemperature, cpuLoad1, cpuLoad5, cpuLoad15
    case gpuUsage, gpuTemperature
    case memoryUsage, memoryUsed, memoryFree, memoryTotal, memoryTemperature
    case networkUpload, networkDownload
    case neuralEngineUsage
    case diskUsage, diskUsed, diskFree, diskTotal
    case batteryPercentage, batteryCapacity, batteryTimeRemaining
    case fan1, fan2, fanAverage

    public var id: String { rawValue }

    public var component: Component {
        switch self {
        case .cpuUsage, .cpuTemperature, .cpuLoad1, .cpuLoad5, .cpuLoad15: .cpu
        case .gpuUsage, .gpuTemperature: .gpu
        case .memoryUsage, .memoryUsed, .memoryFree, .memoryTotal, .memoryTemperature: .memory
        case .networkUpload, .networkDownload: .network
        case .neuralEngineUsage: .neuralEngine
        case .diskUsage, .diskUsed, .diskFree, .diskTotal: .disk
        case .batteryPercentage, .batteryCapacity, .batteryTimeRemaining: .battery
        case .fan1, .fan2, .fanAverage: .fan
        }
    }

    public var title: LocalizedStringResource {
        switch self {
        case .cpuUsage, .gpuUsage, .memoryUsage, .neuralEngineUsage, .diskUsage: "Usage percentage"
        case .cpuTemperature, .gpuTemperature, .memoryTemperature: "Temperature"
        case .cpuLoad1: "Load average (1 min)"
        case .cpuLoad5: "Load average (5 min)"
        case .cpuLoad15: "Load average (15 min)"
        case .memoryUsed, .diskUsed: "Used"
        case .memoryFree, .diskFree: "Free"
        case .memoryTotal, .diskTotal: "Total"
        case .networkUpload: "Upload"
        case .networkDownload: "Download"
        case .batteryPercentage: "Percentage"
        case .batteryCapacity: "Capacity (mAh)"
        case .batteryTimeRemaining: "Time remaining"
        case .fan1: "Fan 1"
        case .fan2: "Fan 2"
        case .fanAverage: "Average"
        }
    }
}
