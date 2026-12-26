import Foundation
import Testing
import VelaCore
@testable import VelaSystem

struct ProcessMonitorTests {
    @Test func sortsLimitsAndHidesRows() {
        let rows = [
            ProcessRow(pid: 0, command: "kernel_task", usage: .cpu(9)),
            ProcessRow(pid: 10, command: "low", usage: .cpu(0.1)),
            ProcessRow(pid: 11, command: "top", usage: .cpu(5)),
            ProcessRow(pid: 12, command: "high", usage: .cpu(2)),
            ProcessRow(pid: 13, command: "middle", usage: .cpu(1)),
        ]
        let readings = ProcessMonitor.readings(from: rows, limit: 2, isListed: { $0 != 11 }, path: { _ in nil })
        #expect(readings.map(\.name) == ["high", "middle"])
    }

    @Test func leavesOutProcessesWithoutTraffic() {
        let rows = [
            ProcessRow(pid: 10, command: "idle", usage: .network(upload: 0, download: 0)),
            ProcessRow(pid: 11, command: "down", usage: .network(upload: 1, download: 5)),
            ProcessRow(pid: 12, command: "up", usage: .network(upload: 9, download: 0)),
        ]
        let readings = ProcessMonitor.readings(from: rows, limit: 5, isListed: { _ in true }, path: { _ in nil })
        #expect(readings.map(\.name) == ["up", "down"])
    }

    @Test(arguments: [
        ("examplebin", "/Applications/Example.app/Contents/MacOS/examplebin", "Example"),
        (
            "Example Helper (",
            "/Applications/Example.app/Frameworks/Example Helper (GPU).app/Contents/MacOS/Example Helper (GPU)",
            "Example Helper (GPU)"
        ),
        ("com.example.long", "/usr/libexec/com.example.longservice", "com.example.longservice"),
        ("node", "/Applications/Example.app/Contents/Resources/bin/node", "node"),
        ("example", "/opt/example/versions/1.2.3", "example"),
        ("caf\u{FFFD}", "/usr/local/bin/café", "café"),
        ("example", nil, "example"),
    ] as [(String, String?, String)])
    func findsTheFullName(command: String, path: String?, expected: String) {
        #expect(ProcessIdentity.name(command: command, path: path) == expected)
    }

    @Test func hidesOwnChildrenAndExitedProcesses() throws {
        let child = Process()
        child.executableURL = URL(filePath: "/bin/sleep")
        child.arguments = ["60"]
        try child.run()
        let pid = child.processIdentifier
        #expect(!ProcessIdentity.isWorthListing(pid))
        child.terminate()
        child.waitUntilExit()
        #expect(!ProcessIdentity.isWorthListing(pid))
        #expect(ProcessIdentity.isWorthListing(1))
    }

    @Test func roundsTheIntervalToWholeSeconds() {
        #expect(ProcessMonitor.wholeSeconds(.milliseconds(200)) == 1)
        #expect(ProcessMonitor.wholeSeconds(.seconds(3)) == 3)
        #expect(ProcessMonitor.wholeSeconds(.seconds(-5)) == 1)
    }

    @Test(arguments: [Component.gpu, .neuralEngine, .disk, .battery, .fan, .bluetooth])
    func finishesAtOnceForOtherComponents(component: Component) async {
        for await _ in ProcessMonitor().stream(by: component, limit: 5, interval: .seconds(1)) {
            Issue.record("Expected no results")
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func streamsMemoryFromThisMac() async throws {
        var iterator = ProcessMonitor().stream(by: .memory, limit: 3, interval: .seconds(1)).makeAsyncIterator()
        let readings = try #require(await iterator.next())
        #expect(readings.count == 3)
        #expect(readings.allSatisfy { $0.pid > 0 && !$0.name.isEmpty })
    }
}
