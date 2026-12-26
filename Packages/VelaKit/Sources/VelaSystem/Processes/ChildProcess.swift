import Foundation

/// A system command-line tool, run directly without a shell.
struct ChildProcess: Sendable {
    var executable: String
    var arguments: [String]

    /// Delivers output in bursts: everything the tool wrote before it paused for a moment.
    /// The tool is killed as soon as the consumer stops, and the stream finishes if the tool exits by itself.
    func output() -> AsyncStream<Data> {
        AsyncStream { continuation in
            let pipe = Pipe()
            let process = makeProcess(output: pipe)
            let reader = pipe.fileHandleForReading
            let source = DispatchSource.makeReadSource(
                fileDescriptor: reader.fileDescriptor, queue: DispatchQueue(label: "ChildProcess", qos: .utility)
            )
            source.setEventHandler {
                let burst = Self.readBurst(from: reader.fileDescriptor)
                if burst.isEmpty {
                    continuation.finish()
                } else {
                    continuation.yield(burst)
                }
            }
            source.setCancelHandler {
                try? reader.close()
            }
            continuation.onTermination = { _ in
                source.cancel()
                if process.isRunning {
                    kill(process.processIdentifier, SIGKILL)
                }
            }
            source.activate()
            do {
                try process.run()
            } catch {
                continuation.finish()
            }
        }
    }

    /// Collects all output, or returns nil and kills the tool if it runs longer than the timeout.
    func collectOutput(timeout: Duration) async -> Data? {
        await withTaskGroup(of: Data?.self) { group in
            group.addTask {
                var collected = Data()
                for await burst in output() {
                    collected.append(burst)
                }
                return Task.isCancelled ? nil : collected
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return nil
            }
            defer { group.cancelAll() }
            return await group.next() ?? nil
        }
    }

    /// The input is a silent pipe because `nettop` uses a full core when it reads /dev/null.
    /// Without a termination handler, Foundation keeps every finished process in memory.
    private func makeProcess(output: Pipe) -> Process {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        process.environment = Self.environment
        process.qualityOfService = .utility
        process.standardInput = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in }
        return process
    }

    /// Fixes the number format, and makes tools flush every line instead of filling a buffer first.
    private static let environment = ["LC_ALL": "en_US.UTF-8", "_STDBUF_O": "L"]

    /// Returns empty data only at the end of the output.
    private static func readBurst(from descriptor: Int32) -> Data {
        let pauseInMilliseconds: Int32 = 100
        let maximumSize = 1 << 20
        var burst = Data()
        var chunk = [UInt8](repeating: 0, count: 1 << 16)
        var request = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
        repeat {
            let count = read(descriptor, &chunk, chunk.count)
            guard count > 0 else { break }
            burst.append(contentsOf: chunk[..<count])
        } while burst.count < maximumSize && poll(&request, 1, pauseInMilliseconds) > 0
        return burst
    }
}
