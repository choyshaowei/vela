import Foundation
import VelaCore

/// One row as a tool printed it, before the process is identified.
struct ProcessRow: Equatable {
    var pid: Int32
    var command: String
    var usage: ProcessReading.Usage
}

/// The tools that can list processes, with their arguments and output formats.
enum ProcessTool: Equatable, Sendable {
    case topCPU, topMemory, nettop

    /// Returns nil for components that have no per-process usage.
    init?(_ component: Component) {
        switch component {
        case .cpu: self = .topCPU
        case .memory: self = .topMemory
        case .network: self = .nettop
        case .gpu, .neuralEngine, .disk, .battery, .fan, .bluetooth: return nil
        }
    }

    /// First tables count from launch. The second CPU table is also too low, because `top` includes
    /// its own start-up time in the period.
    var invalidTables: Int {
        switch self {
        case .topCPU: 2
        case .topMemory: 0
        case .nettop: 1
        }
    }

    /// Zero samples means no end. Loopback traffic is left out so that the rates match the network card.
    func command(samples: Int, seconds: Int, rows: Int) -> ChildProcess {
        switch self {
        case .topCPU: Self.top(key: "cpu", samples: samples, seconds: seconds, rows: rows)
        case .topMemory: Self.top(key: "mem", samples: samples, seconds: seconds, rows: rows)
        case .nettop:
            ChildProcess(executable: "/usr/bin/nettop", arguments: [
                "-P", "-d", "-x", "-n", "-L", "\(samples)", "-s", "\(seconds)",
                "-t", "external", "-t", "undefined", "-J", "bytes_in,bytes_out",
            ])
        }
    }

    func isHeader(_ line: String) -> Bool {
        line.hasPrefix(self == .nettop ? ",bytes_in,bytes_out" : "PID ")
    }

    func row(_ line: String, seconds: Int) -> ProcessRow? {
        self == .nettop ? nettopRow(line, seconds: seconds) : topRow(line)
    }

    private static func top(key: String, samples: Int, seconds: Int, rows: Int) -> ChildProcess {
        ChildProcess(executable: "/usr/bin/top", arguments: [
            "-l", "\(samples)", "-s", "\(seconds)", "-n", "\(rows)", "-o", key, "-stats", "pid,\(key),command",
        ])
    }

    /// Parses `626  1018M+ WindowServer`. The command is last because it can contain spaces.
    private func topRow(_ line: String) -> ProcessRow? {
        let columns = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        guard columns.count == 3, let pid = Int32(columns[0].trimmingCharacters(in: ["*", "+", "-"])) else {
            return nil
        }
        let command = columns[2].trimmingCharacters(in: .whitespaces)
        if self == .topMemory {
            guard let bytes = Self.bytes(columns[1]) else { return nil }
            return ProcessRow(pid: pid, command: command, usage: .memory(bytes: bytes))
        }
        guard let percent = Double(columns[1]), percent.isFinite, percent >= 0 else { return nil }
        return ProcessRow(pid: pid, command: command, usage: .cpu(percent / 100))
    }

    /// Parses `Example Helper (.1364,1200,300,`. It reads from the end because a name can contain dots and commas.
    private func nettopRow(_ line: String, seconds: Int) -> ProcessRow? {
        let columns = line.split(separator: ",", omittingEmptySubsequences: false)
        guard columns.count >= 4, seconds > 0,
              let received = Double(columns[columns.count - 3]), received.isFinite,
              let sent = Double(columns[columns.count - 2]), sent.isFinite
        else { return nil }
        let process = columns.dropLast(3).joined(separator: ",")
        guard let dot = process.lastIndex(of: "."), let pid = Int32(process[process.index(after: dot)...]) else {
            return nil
        }
        let usage = ProcessReading.Usage.network(
            upload: max(sent, 0) / Double(seconds), download: max(received, 0) / Double(seconds)
        )
        return ProcessRow(pid: pid, command: String(process[..<dot]), usage: usage)
    }

    /// Reads sizes such as `843M`, `1152K+` or `0B`, where the sign only marks a change since the last sample.
    static func bytes(_ text: some StringProtocol) -> UInt64? {
        var number = text.trimmingCharacters(in: ["+", "-"])
        let multipliers: [Character: Double] = ["B": 1, "K": 0x1p10, "M": 0x1p20, "G": 0x1p30, "T": 0x1p40]
        var multiplier = 1.0
        if let suffix = number.last, let match = multipliers[suffix] {
            multiplier = match
            number.removeLast()
        }
        guard let value = Double(number), value >= 0 else { return nil }
        return UInt64(exactly: (value * multiplier).rounded())
    }
}

/// Follows the repeating tables that a tool prints and keeps the newest one.
struct ProcessTableParser {
    private let tool: ProcessTool
    private let seconds: Int
    private var tablesToSkip: Int
    private var buffer = LineBuffer()
    private var rows: [ProcessRow]?

    init(tool: ProcessTool, seconds: Int) {
        self.tool = tool
        self.seconds = seconds
        tablesToSkip = tool.invalidTables
    }

    /// Returns the newest table if the output changed it. A later call can return the same table with more rows.
    mutating func newestTable(adding output: Data) -> [ProcessRow]? {
        var hasChanged = false
        for line in buffer.lines(adding: output) {
            if tool.isHeader(line) {
                hasChanged = tablesToSkip == 0
                rows = hasChanged ? [] : nil
                tablesToSkip = max(tablesToSkip - 1, 0)
            } else if rows != nil, let row = tool.row(line, seconds: seconds) {
                rows?.append(row)
                hasChanged = true
            }
        }
        return hasChanged ? rows : nil
    }
}
