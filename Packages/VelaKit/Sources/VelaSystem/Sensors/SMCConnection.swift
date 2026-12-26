import IOKit

/// An open channel to the System Management Controller. Opening fails in virtual machines and in sandboxed widgets.
final class SMCConnection {
    /// A key whose type is already known, so each later read costs one driver call instead of two.
    struct Sensor: Sendable {
        let key: FourCharCode
        let type: SMCDataType
        let size: UInt32
    }

    private static let driverSelector: UInt32 = 2

    private let connection: io_connect_t

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        var connection: io_connect_t = IO_OBJECT_NULL
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == kIOReturnSuccess else { return nil }
        self.connection = connection
    }

    deinit {
        IOServiceClose(connection)
    }

    /// Returns nil when this Mac lacks the key or stores it in a format Vela does not read.
    func sensor(_ name: String) -> Sensor? {
        guard let key = FourCharCode(name),
              let info = send(SMCMessage(.keyInfo, key: key)),
              let type = SMCDataType(code: FourCharCode(rawValue: info.dataType)),
              Int(info.dataSize) == type.size
        else { return nil }
        return Sensor(key: key, type: type, size: info.dataSize)
    }

    func value(of sensor: Sensor) -> Double? {
        guard let reply = send(SMCMessage(.read, key: sensor.key, dataSize: sensor.size)) else { return nil }
        return withUnsafeBytes(of: reply.payload) { sensor.type.decode($0) }
    }

    /// Returns false when the SMC refuses. Only root may write, and only some keys can be written.
    @discardableResult
    func write(_ value: Double, to sensor: Sensor) -> Bool {
        guard let bytes = sensor.type.encode(value) else { return false }
        var message = SMCMessage(.write, key: sensor.key, dataSize: sensor.size)
        withUnsafeMutableBytes(of: &message.payload) { $0.copyBytes(from: bytes) }
        return send(message) != nil
    }

    private func send(_ message: SMCMessage) -> SMCMessage? {
        var request = message
        var reply = SMCMessage()
        var replySize = MemoryLayout<SMCMessage>.stride
        let status = IOConnectCallStructMethod(
            connection, Self.driverSelector, &request, MemoryLayout<SMCMessage>.stride, &reply, &replySize
        )
        return status == kIOReturnSuccess && reply.result == 0 ? reply : nil
    }
}
