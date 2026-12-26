import Foundation
import Testing
import VelaCore
@testable import VelaSystem

struct ProcessTableTests {
    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    private func newestTable(_ tool: ProcessTool, seconds: Int = 3, chunks: [Data]) -> [ProcessRow]? {
        var parser = ProcessTableParser(tool: tool, seconds: seconds)
        return chunks.reduce(nil) { newest, chunk in parser.newestTable(adding: chunk) ?? newest }
    }

    @Test(arguments: [1, 2, 7, 64, 100_000])
    func readsCPUTableFromChunksOfAnySize(size: Int) throws {
        let data = try fixture("top-cpu")
        let chunks = stride(from: 0, to: data.count, by: size).map { data[$0..<min($0 + size, data.count)] }
        #expect(newestTable(.topCPU, chunks: chunks) == [
            ProcessRow(pid: 501, command: "Example Browser", usage: .cpu(1)),
            ProcessRow(pid: 502, command: "Café 日本 app", usage: .cpu(394.4 / 100)),
            ProcessRow(pid: 0, command: "kernel_task", usage: .cpu(0.09)),
            ProcessRow(pid: 503, command: "Example Helper (", usage: .cpu(0.055)),
            ProcessRow(pid: 1, command: "launchd", usage: .cpu(0.004)),
        ])
    }

    @Test func skipsTheFirstTwoCPUTables() {
        var parser = ProcessTableParser(tool: .topCPU, seconds: 1)
        let table = Data("PID %CPU COMMAND\n501 50.0 example\n".utf8)
        #expect(parser.newestTable(adding: table) == nil)
        #expect(parser.newestTable(adding: table) == nil)
        #expect(parser.newestTable(adding: table)?.count == 1)
    }

    @Test func addsLateRowsToTheSameTable() {
        var parser = ProcessTableParser(tool: .topMemory, seconds: 1)
        #expect(parser.newestTable(adding: Data("PID MEM COMMAND\n501 1M one\n502 2".utf8))?.count == 1)
        #expect(parser.newestTable(adding: Data("M two\n".utf8))?.count == 2)
        #expect(parser.newestTable(adding: Data("Processes: 2 total\n".utf8)) == nil)
    }

    @Test func readsMemorySizes() throws {
        #expect(newestTable(.topMemory, chunks: [try fixture("top-memory")])?.map(\.usage) == [
            .memory(bytes: 1018 << 20), .memory(bytes: 3 << 29), .memory(bytes: 1152 << 10), .memory(bytes: 0),
        ])
        #expect(ProcessTool.bytes("12X") == nil)
        #expect(ProcessTool.bytes("") == nil)
        #expect(ProcessTool.bytes("999999999T") == nil)
    }

    @Test func convertsNetworkDeltasToRates() throws {
        #expect(newestTable(.nettop, chunks: [try fixture("nettop")]) == [
            ProcessRow(pid: 1, command: "launchd", usage: .network(upload: 0, download: 0)),
            ProcessRow(pid: 501, command: "Example Browser", usage: .network(upload: 200, download: 1000)),
            ProcessRow(pid: 502, command: "Example Helper (", usage: .network(upload: 10000, download: 400)),
            ProcessRow(pid: 503, command: "com.example.age", usage: .network(upload: 13, download: 0)),
        ])
    }

    @Test(arguments: [ProcessTool.topCPU, .topMemory, .nettop])
    func ignoresMalformedLines(tool: ProcessTool) {
        let lines = ["", ",", ",,,", "501", "501 12", "x 1.0 name", "name.x,1,2,", "name.5,a,b,", "501 nan x", "\u{0}"]
        #expect(lines.allSatisfy { tool.row($0, seconds: 1) == nil })
        #expect(newestTable(tool, chunks: [Data([0xFF, 0xFE, 0x0A]), Data("no table here\n".utf8)]) == nil)
    }
}
