/// The number formats used by the sensors Vela reads. Floats are little-endian, older formats are big-endian.
enum SMCDataType: String, CaseIterable, Sendable {
    case float = "flt "
    case unsignedFixedPoint = "fpe2"
    case signedFixedPoint = "sp78"
    case uint8 = "ui8 "
    case uint16 = "ui16"

    init?(code: FourCharCode) {
        guard let type = Self.allCases.first(where: { FourCharCode($0.rawValue) == code }) else { return nil }
        self = type
    }

    var size: Int {
        switch self {
        case .float: 4
        case .unsignedFixedPoint, .signedFixedPoint, .uint16: 2
        case .uint8: 1
        }
    }

    /// Returns nil when the value does not fit the format.
    func encode(_ value: Double) -> [UInt8]? {
        switch self {
        case .float:
            return withUnsafeBytes(of: Float(value).bitPattern.littleEndian, Array.init)
        case .unsignedFixedPoint:
            return UInt16(exactly: (value * 4).rounded()).map { withUnsafeBytes(of: $0.bigEndian, Array.init) }
        case .uint8:
            return UInt8(exactly: value).map { [$0] }
        case .signedFixedPoint, .uint16:
            return nil
        }
    }

    func decode(_ bytes: UnsafeRawBufferPointer) -> Double? {
        guard bytes.count >= size else { return nil }
        switch self {
        case .float:
            let value = Float(bitPattern: UInt32(littleEndian: bytes.loadUnaligned(as: UInt32.self)))
            return value.isFinite ? Double(value) : nil
        case .unsignedFixedPoint:
            return Double(UInt16(bigEndian: bytes.loadUnaligned(as: UInt16.self))) / 4
        case .signedFixedPoint:
            return Double(Int16(bigEndian: bytes.loadUnaligned(as: Int16.self))) / 256
        case .uint8:
            return Double(bytes[0])
        case .uint16:
            return Double(UInt16(bigEndian: bytes.loadUnaligned(as: UInt16.self)))
        }
    }
}
