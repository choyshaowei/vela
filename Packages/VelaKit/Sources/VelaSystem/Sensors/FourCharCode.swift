/// A four-letter name packed into 32 bits, which is how the SMC labels both its keys and its data types.
struct FourCharCode: Hashable, Sendable {
    let rawValue: UInt32

    init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    init?(_ name: String) {
        guard name.utf8.count == 4, name.utf8.allSatisfy({ $0 < 0x80 }) else { return nil }
        rawValue = name.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }
}
