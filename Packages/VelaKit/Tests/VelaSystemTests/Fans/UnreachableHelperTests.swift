import Testing
import VelaCore
@testable import VelaSystem

@MainActor
struct UnreachableHelperTests {
    /// A failed call arrives on another thread, which once crashed Vela at every launch.
    @Test(.timeLimit(.minutes(1)))
    func aMissingHelperThrowsEveryTime() async {
        let connection = FanHelperConnection(serviceName: "com.shaoweichoy.vela.tests.missing")
        for _ in 0..<3 {
            await #expect(throws: (any Error).self) { try await connection.apply(FanPolicy(mode: .fixed)) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func disconnectingDuringACallThrows() async {
        let connection = FanHelperConnection(serviceName: "com.shaoweichoy.vela.tests.missing")
        let call = Task { try await connection.apply(FanPolicy(mode: .fixed)) }
        await Task.yield()
        connection.disconnect()
        await #expect(throws: (any Error).self) { try await call.value }
    }
}
