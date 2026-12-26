import CoreFoundation
import Darwin

/// Fallback for unknown chips: general on-die sensors that do not say which part they measure.
/// The functions are private, so they are looked up at runtime and a missing one only disables this reader.
final class DieThermometer {
    private typealias CreateClient = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias GetFloatValue = @convention(c) (AnyObject, Int32) -> Double

    private static let temperatureEvent: Int64 = 15
    private static let temperatureField: Int32 = 15 << 16
    private static let matching = ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5]

    private let client: AnyObject
    private let sensors: [AnyObject]
    private let copyEvent: CopyEvent
    private let getFloatValue: GetFloatValue

    init?() {
        guard let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return nil }

        func function<Function>(_ name: String, as type: Function.Type) -> Function? {
            dlsym(library, name).map { unsafeBitCast($0, to: type) }
        }

        guard let createClient = function("IOHIDEventSystemClientCreate", as: CreateClient.self),
              let setMatching = function("IOHIDEventSystemClientSetMatching", as: SetMatching.self),
              let copyServices = function("IOHIDEventSystemClientCopyServices", as: CopyServices.self),
              let copyProperty = function("IOHIDServiceClientCopyProperty", as: CopyProperty.self),
              let copyEvent = function("IOHIDServiceClientCopyEvent", as: CopyEvent.self),
              let getFloatValue = function("IOHIDEventGetFloatValue", as: GetFloatValue.self),
              let client = createClient(kCFAllocatorDefault)?.takeRetainedValue()
        else { return nil }

        _ = setMatching(client, Self.matching as CFDictionary)
        let services = copyServices(client)?.takeRetainedValue() as? [AnyObject] ?? []
        var names: Set<String> = []
        let sensors = services.filter { service in
            guard let name = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String else { return false }
            return name.hasPrefix("PMU tdie") && names.insert(name).inserted
        }
        guard !sensors.isEmpty else { return nil }

        self.client = client
        self.sensors = sensors
        self.copyEvent = copyEvent
        self.getFloatValue = getFloatValue
    }

    func read() -> Double? {
        Temperature.average(sensors.compactMap { sensor in
            guard let event = copyEvent(sensor, Self.temperatureEvent, 0, 0)?.takeRetainedValue() else { return nil }
            return getFloatValue(event, Self.temperatureField)
        })
    }
}
