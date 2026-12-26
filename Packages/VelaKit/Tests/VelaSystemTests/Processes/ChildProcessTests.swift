import Foundation
import Testing
@testable import VelaSystem

@Suite(.timeLimit(.minutes(1)))
struct ChildProcessTests {
    @Test func collectsOutputWithAStableLocale() async {
        let output = await ChildProcess(executable: "/usr/bin/env", arguments: []).collectOutput(timeout: .seconds(30))
        #expect(output.map { String(decoding: $0, as: UTF8.self) }?.contains("LC_ALL=en_US.UTF-8\n") == true)
    }

    @Test func collectsMoreThanOnePipeBuffer() async {
        let tool = ChildProcess(executable: "/usr/bin/head", arguments: ["-c", "3000000", "/dev/zero"])
        #expect(await tool.collectOutput(timeout: .seconds(30))?.count == 3_000_000)
    }

    @Test func finishesWhenTheToolIsMissing() async {
        let output = await ChildProcess(executable: "/nonexistent", arguments: []).collectOutput(timeout: .seconds(30))
        #expect(output == Data())
    }

    @Test func givesUpAfterTheTimeout() async {
        let tool = ChildProcess(executable: "/bin/sleep", arguments: ["60"])
        #expect(await tool.collectOutput(timeout: .milliseconds(100)) == nil)
    }

    @Test func killsTheToolWhenTheConsumerStops() async throws {
        let tool = ChildProcess(executable: "/bin/sh", arguments: ["-c", "echo $$; exec sleep 60"])
        let pid = try await firstNumber(from: tool)
        for _ in 0..<500 where kill(pid, 0) == 0 {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(kill(pid, 0) == -1)
    }

    private func firstNumber(from tool: ChildProcess) async throws -> Int32 {
        var text = ""
        for await output in tool.output() {
            text = String(decoding: output, as: UTF8.self)
            break
        }
        return try #require(Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)))
    }
}
