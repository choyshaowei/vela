import Foundation
import VelaCore

/// Lists the busiest processes. It reads the output of `top` and `nettop`, because macOS does not let
/// an ordinary app measure processes that belong to the system.
public struct ProcessMonitor: Sendable {
    public init() {}

    /// Streams the busiest processes, busiest first, until the consumer is cancelled or releases the stream.
    /// Intervals are whole seconds. A faster run fills in until the first valid result at the full interval.
    public func stream(by component: Component, limit: Int, interval: Duration) -> AsyncStream<[ProcessReading]> {
        guard let tool = ProcessTool(component), limit > 0 else {
            return AsyncStream { $0.finish() }
        }
        let seconds = Self.wholeSeconds(interval)
        let earlySamples = seconds > 1 ? min(tool.invalidTables * seconds, 10) : 0
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task.detached(priority: .utility) {
                await withTaskGroup { group in
                    if earlySamples > 0 {
                        group.addTask {
                            _ = await Self.run(
                                tool, samples: earlySamples, seconds: 1, limit: limit, into: continuation
                            )
                        }
                    }
                    group.addTask {
                        while await Self.run(tool, samples: 0, seconds: seconds, limit: limit, into: continuation) {
                            try? await Task.sleep(for: .seconds(seconds))
                        }
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Runs the tool until it exits. Returns whether to start it again, which is pointless if it printed nothing.
    private static func run(
        _ tool: ProcessTool, samples: Int, seconds: Int, limit: Int,
        into continuation: AsyncStream<[ProcessReading]>.Continuation
    ) async -> Bool {
        let hiddenRows = 8
        let command = tool.command(samples: samples, seconds: seconds, rows: limit + hiddenRows)
        var parser = ProcessTableParser(tool: tool, seconds: seconds)
        var hasPrinted = false
        for await output in command.output() {
            hasPrinted = true
            guard let rows = parser.newestTable(adding: output) else { continue }
            continuation.yield(readings(from: rows, limit: limit))
        }
        return hasPrinted && !Task.isCancelled
    }

    /// Leaves out the kernel, Vela's own tools, exited processes and processes without network traffic.
    static func readings(
        from rows: [ProcessRow], limit: Int,
        isListed: (Int32) -> Bool = ProcessIdentity.isWorthListing,
        path: (Int32) -> String? = ProcessIdentity.path
    ) -> [ProcessReading] {
        rows.filter { $0.pid > 0 && $0.usage != .network(upload: 0, download: 0) && isListed($0.pid) }
            .sorted { ($0.usage.magnitude, $1.pid) > ($1.usage.magnitude, $0.pid) }
            .prefix(limit)
            .map { row in
                let path = path(row.pid)
                let name = ProcessIdentity.name(command: row.command, path: path)
                return ProcessReading(pid: row.pid, name: name, path: path, usage: row.usage)
            }
    }

    static func wholeSeconds(_ interval: Duration) -> Int {
        let seconds = (interval / .seconds(1)).rounded()
        return Int(min(max(seconds, 1), 3600))
    }
}

extension ProcessReading.Usage {
    fileprivate var magnitude: Double {
        switch self {
        case .cpu(let cores): cores
        case .memory(let bytes): Double(bytes)
        case .network(let upload, let download): upload + download
        }
    }
}
