import Darwin

enum HostInfo {
    /// Kept for the life of the process because every `mach_host_self` call adds a port reference.
    static let port = mach_host_self()

    static func sysctl<Value: BitwiseCopyable>(_ name: String, initial: Value) -> Value? {
        var value = initial
        var size = MemoryLayout<Value>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0, size == MemoryLayout<Value>.size else { return nil }
        return value
    }
}
