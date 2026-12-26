import Foundation
import Synchronization
import Testing
import VelaCore
@testable import VelaSystem

/// Records what the controller asks of the fans.
private final class FakeFans: FanHardware, Sendable {
    struct State {
        var isInControl = false
        var levels: [Double] = []
        var releases = 0
        var takeovers = 0
        var takeover: @Sendable () async throws -> Void = {}
        var canRelease = true
    }

    let state = Mutex(State())
    var isInControl: Bool { state.withLock(\.isInControl) }
    var lastLevel: Double? { state.withLock(\.levels.last) }
    var releases: Int { state.withLock(\.releases) }

    func takeControl(isolation _: isolated (any Actor)?) async throws {
        try await state.withLock { $0.takeovers += 1; return $0.takeover }()
        state.withLock { $0.isInControl = true }
    }

    func setLevel(_ level: Double) throws {
        state.withLock { $0.levels.append(level) }
    }

    func release() throws {
        try state.withLock {
            $0.releases += 1
            guard $0.canRelease else { throw FanControlFailure.notReleased }
            $0.isInControl = false
        }
    }
}

private final class FakeSensors: Sendable {
    let reading: Mutex<SensorReading?>
    let isUnderPressure = Mutex(false)

    init(cpu: Double?, gpu: Double? = 40) {
        reading = Mutex(SensorReading(cpuTemperature: cpu, gpuTemperature: gpu))
    }

    func set(cpu: Double?) {
        reading.withLock { $0?.cpuTemperature = cpu }
    }
}

struct FanControllerTests {
    private let fans = FakeFans()

    private func controller(_ sensors: FakeSensors) -> FanController {
        FanController(
            hardware: fans, interval: .milliseconds(2),
            isUnderPressure: { sensors.isUnderPressure.withLock { $0 } },
            readSensors: { sensors.reading.withLock { $0 } }
        )
    }

    private func wait(until condition: () async -> Bool) async -> Bool {
        for _ in 0..<1000 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(2))
        }
        return false
    }

    private let fixed = FanPolicy(mode: .fixed, fixedLevel: 0.3)

    @Test func automaticNeverTouchesTheFans() async {
        #expect(await controller(FakeSensors(cpu: 60)).apply(FanPolicy()) == .automatic)
        #expect(fans.state.withLock { $0.takeovers + $0.releases + $0.levels.count } == 0)
    }

    @Test func holdsAFixedSpeedAndThenReleases() async {
        let controller = controller(FakeSensors(cpu: 60))
        #expect(await controller.apply(fixed) == .starting)
        #expect(await wait { await controller.apply(fixed) == .active })
        #expect(fans.lastLevel == 0.3)
        #expect(await controller.apply(FanPolicy()) == .automatic)
        #expect(!fans.isInControl)
    }

    @Test func runsAtFullSpeedUntilCooledDown() async {
        let sensors = FakeSensors(cpu: 96)
        let controller = controller(sensors)
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .overheating })
        #expect(fans.lastLevel == 1)
        sensors.set(cpu: 88)
        try? await Task.sleep(for: .milliseconds(30))
        #expect(await controller.apply(fixed) == .overheating)
        sensors.set(cpu: 80)
        #expect(await wait { await controller.apply(fixed) == .active })
        #expect(fans.lastLevel == 0.3)
        await controller.stop()
    }

    @Test func thermalPressureCountsAsOverheating() async {
        let sensors = FakeSensors(cpu: 60)
        sensors.isUnderPressure.withLock { $0 = true }
        let controller = controller(sensors)
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .overheating })
        await controller.stop()
    }

    @Test func givesUpWithoutACPUTemperature() async {
        let controller = controller(FakeSensors(cpu: nil))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .failed(.temperatureUnavailable) })
        #expect(fans.state.withLock(\.takeovers) == 0)
    }

    @Test func releasesWhenTemperaturesDisappear() async {
        let sensors = FakeSensors(cpu: 60)
        let controller = controller(sensors)
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        sensors.set(cpu: nil)
        #expect(await wait { await controller.apply(fixed) == .failed(.temperatureUnavailable) })
        #expect(!fans.isInControl)
    }

    @Test func releasesWhenTheTakeoverIsRejected() async {
        fans.state.withLock { $0.takeover = { throw FanControlFailure.rejected } }
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .failed(.rejected) })
        #expect(fans.releases == 1)
        #expect(await controller.apply(FanPolicy()) == .automatic)
    }

    @Test func stoppingCancelsATakeoverBeforeReleasing() async {
        fans.state.withLock { $0.takeover = { try await Task.sleep(for: .seconds(60)) } }
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { fans.state.withLock(\.takeovers) == 1 })
        await controller.stop()
        #expect(!fans.isInControl)
        #expect(fans.releases == 1)
    }

    @Test func takesOverAgainAfterMacOSReclaimsTheFans() async {
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        fans.state.withLock { $0.isInControl = false }
        #expect(await wait { fans.isInControl })
        await controller.stop()
    }

    @Test func reportsAFailedRelease() async {
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        fans.state.withLock { $0.canRelease = false }
        #expect(await controller.apply(FanPolicy()) == .failed(.notReleased))
        fans.state.withLock { $0.canRelease = true }
        #expect(await controller.apply(FanPolicy()) == .automatic)
    }

    @Test func keepsTryingToReleaseAtFullSpeed() async {
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        fans.state.withLock { $0.canRelease = false }
        await controller.stop()
        #expect(await wait { fans.lastLevel == 1 })
        fans.state.withLock { $0.canRelease = true }
        #expect(await wait { !fans.isInControl })
    }

    @Test func shuttingDownRefusesNewPolicies() async {
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        async let isReleased = controller.shutDown()
        for _ in 0..<20 { _ = await controller.apply(FanPolicy(mode: .fixed, fixedLevel: .random(in: 0...1))) }
        #expect(await isReleased)
        try? await Task.sleep(for: .milliseconds(20))
        #expect(!fans.isInControl)
    }

    @Test func shuttingDownReportsFansThatStayManual() async {
        let controller = controller(FakeSensors(cpu: 60))
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .active })
        fans.state.withLock { $0.canRelease = false }
        #expect(await controller.shutDown() == false)
    }

    @Test func oneVeryHotCoreCountsAsOverheating() async {
        let sensors = FakeSensors(cpu: 70)
        sensors.reading.withLock { $0?.peakTemperature = 106 }
        let controller = controller(sensors)
        _ = await controller.apply(fixed)
        #expect(await wait { await controller.apply(fixed) == .overheating })
        await controller.stop()
    }

    @Test func slowsDownGradually() async {
        let sensors = FakeSensors(cpu: 85)
        let controller = controller(sensors)
        let policy = FanPolicy(mode: .temperature)
        _ = await controller.apply(policy)
        #expect(await wait { fans.lastLevel == 1 })
        sensors.set(cpu: 45)
        #expect(await wait { fans.lastLevel == 0 })
        await controller.stop()
        let levels = fans.state.withLock(\.levels)
        #expect(zip(levels, levels.dropFirst()).allSatisfy { $0 - $1 <= 0.0301 })
    }
}

struct FanHelperServiceTests {
    private func connect(to listener: NSXPCListener) -> NSXPCConnection {
        let connection = NSXPCConnection(listenerEndpoint: listener.endpoint)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.resume()
        return connection
    }

    private func send(_ data: Data, over connection: NSXPCConnection) async -> Data? {
        await withCheckedContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in continuation.resume(returning: nil) }
            (proxy as? any FanHelperProtocol)?.apply(data) { continuation.resume(returning: $0) }
        }
    }

    @Test func releasesTheFansWhenTheAppDisconnects() async throws {
        let fans = FakeFans()
        let controller = FanController(hardware: fans, interval: .milliseconds(2)) {
            SensorReading(cpuTemperature: 60, gpuTemperature: 50)
        }
        let service = FanHelperService(controller: controller) { _ in }
        let listener = NSXPCListener.anonymous()
        listener.delegate = service
        listener.resume()

        let connection = connect(to: listener)
        #expect(await send(Data("nonsense".utf8), over: connection) == nil)
        let reply = try #require(await send(JSONEncoder().encode(FanPolicy(mode: .fixed)), over: connection))
        #expect(try JSONDecoder().decode(FanControlStatus.self, from: reply) == .starting)
        for _ in 0..<500 where !fans.isInControl { try await Task.sleep(for: .milliseconds(2)) }
        #expect(fans.isInControl)

        connection.invalidate()
        for _ in 0..<500 where fans.isInControl { try await Task.sleep(for: .milliseconds(2)) }
        #expect(!fans.isInControl)
        listener.invalidate()
    }
}

struct FanHelperConnectionTests {
    private let fans = FakeFans()

    private func startListener() -> (NSXPCListener, FanHelperService) {
        let controller = FanController(hardware: fans, interval: .milliseconds(2)) {
            SensorReading(cpuTemperature: 60, gpuTemperature: 50)
        }
        let service = FanHelperService(controller: controller) { _ in }
        let listener = NSXPCListener.anonymous()
        listener.delegate = service
        listener.resume()
        return (listener, service)
    }

    private func connect(to listener: NSXPCListener) -> NSXPCConnection {
        let connection = NSXPCConnection(listenerEndpoint: listener.endpoint)
        connection.remoteObjectInterface = NSXPCInterface(with: (any FanHelperProtocol).self)
        connection.resume()
        return connection
    }

    private func apply(_ policy: FanPolicy, over connection: NSXPCConnection) async throws -> FanControlStatus {
        let data = try JSONEncoder().encode(policy)
        let reply: Data? = await withCheckedContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in continuation.resume(returning: nil) }
            (proxy as? any FanHelperProtocol)?.apply(data) { continuation.resume(returning: $0) }
        }
        return try JSONDecoder().decode(FanControlStatus.self, from: #require(reply))
    }

    @Test func disconnectingRightAfterARequestReleasesTheFans() async throws {
        let (listener, service) = startListener()
        let data = try JSONEncoder().encode(FanPolicy(mode: .fixed))
        for _ in 0..<300 {
            let connection = connect(to: listener)
            (connection.remoteObjectProxy as? any FanHelperProtocol)?.apply(data) { _ in }
            connection.invalidate()
        }
        try await Task.sleep(for: .milliseconds(300))
        for _ in 0..<500 where fans.isInControl { try await Task.sleep(for: .milliseconds(4)) }
        #expect(!fans.isInControl)
        withExtendedLifetime(service) { listener.invalidate() }
    }

    @Test func aSecondAppCannotOverruleTheFirst() async throws {
        let (listener, service) = startListener()
        let first = connect(to: listener)
        let second = connect(to: listener)
        let fixed = FanPolicy(mode: .fixed)
        #expect(try await apply(fixed, over: first) == .starting)
        #expect(try await apply(FanPolicy(mode: .temperature), over: second) == .failed(.inUse))
        #expect(try await apply(FanPolicy(), over: second) == .automatic)
        for _ in 0..<500 where !fans.isInControl { try await Task.sleep(for: .milliseconds(2)) }
        #expect(fans.isInControl)
        #expect(try await apply(FanPolicy(), over: first) == .automatic)
        #expect(try await apply(fixed, over: second) == .starting)
        first.invalidate()
        second.invalidate()
        withExtendedLifetime(service) { listener.invalidate() }
    }
}

struct FanEncodingTests {
    @Test(arguments: [(SMCDataType.float, 3350.0), (.unsignedFixedPoint, 3350.25), (.uint8, 1)])
    func encodedValuesDecodeToTheSameNumber(type: SMCDataType, value: Double) throws {
        let bytes = try #require(type.encode(value))
        #expect(bytes.count == type.size)
        #expect(bytes.withUnsafeBytes(type.decode) == value)
    }

    @Test func rejectsValuesThatDoNotFit() {
        #expect(SMCDataType.uint8.encode(300) == nil)
        #expect(SMCDataType.unsignedFixedPoint.encode(-5) == nil)
    }
}
