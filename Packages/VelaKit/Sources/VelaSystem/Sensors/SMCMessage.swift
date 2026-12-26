/// The 80-byte block exchanged with the AppleSMC driver. Field order and padding must match the kernel's C struct.
struct SMCMessage {
    enum Command: UInt8 {
        case read = 5
        case write = 6
        case keyInfo = 9
    }

    typealias Payload = (UInt64, UInt64, UInt64, UInt64)

    var key: UInt32 = 0
    var reserved: (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32) = (0, 0, 0, 0, 0, 0)
    var dataSize: UInt32 = 0
    var dataType: UInt32 = 0
    var dataAttributes: UInt8 = 0
    var padding: (UInt8, UInt8, UInt8) = (0, 0, 0)
    var result: UInt8 = 0
    var status: UInt8 = 0
    var command: UInt8 = 0
    var index: UInt32 = 0
    var payload: Payload = (0, 0, 0, 0)

    init() {}

    init(_ command: Command, key: FourCharCode, dataSize: UInt32 = 0) {
        self.key = key.rawValue
        self.dataSize = dataSize
        self.command = command.rawValue
    }
}
