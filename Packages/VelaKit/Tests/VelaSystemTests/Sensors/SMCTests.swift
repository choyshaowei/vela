import Testing
@testable import VelaSystem

struct SMCTests {
    @Test func messageMatchesTheKernelStruct() {
        #expect(MemoryLayout<SMCMessage>.stride == 80)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.dataSize) == 28)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.dataType) == 32)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.result) == 40)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.command) == 42)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.index) == 44)
        #expect(MemoryLayout<SMCMessage>.offset(of: \.payload) == 48)
    }

    @Test func messageCarriesTheCommand() throws {
        let key = try #require(FourCharCode("PSTR"))
        let message = SMCMessage(.read, key: key, dataSize: 4)
        #expect(message.key == 0x5053_5452)
        #expect(message.command == 5)
        #expect(message.dataSize == 4)
        #expect(SMCMessage(.keyInfo, key: key).command == 9)
    }

    @Test(arguments: ["", "Tp0", "Tp011", "Tp0é", "Té0"])
    func keysNeedFourASCIICharacters(name: String) {
        #expect(FourCharCode(name) == nil)
    }

    @Test(arguments: [
        ("flt ", [0x00, 0x00, 0x4a, 0x42], 50.5),
        ("flt ", [0x00, 0x00, 0x80, 0xbf], -1),
        ("fpe2", [0x12, 0x34], 1165),
        ("sp78", [0x32, 0x80], 50.5),
        ("sp78", [0xff, 0x00], -1),
        ("ui8 ", [0x02], 2),
        ("ui16", [0x01, 0x02], 258),
    ] as [(String, [UInt8], Double)])
    func decodesNumbers(type: String, bytes: [UInt8], expected: Double) throws {
        #expect(try decode(bytes, as: type) == expected)
    }

    @Test func rejectsShortAndInvalidData() throws {
        #expect(try decode([0x00, 0x00], as: "flt ") == nil)
        #expect(try decode([], as: "ui8 ") == nil)
        #expect(try decode([0x00, 0x00, 0xc0, 0x7f], as: "flt ") == nil)
        #expect(try decode([0x00, 0x00, 0x80, 0x7f], as: "flt ") == nil)
    }

    @Test func ignoresUnknownTypes() throws {
        #expect(try SMCDataType(code: #require(FourCharCode("hex_"))) == nil)
    }

    private func decode(_ bytes: [UInt8], as type: String) throws -> Double? {
        let code = try #require(FourCharCode(type))
        let dataType = try #require(SMCDataType(code: code))
        return bytes.withUnsafeBytes { dataType.decode($0) }
    }
}
