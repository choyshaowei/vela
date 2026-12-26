import Testing
import VelaCore
@testable import VelaUI

/// Stands in for the installed helper and records what it was asked.
@MainActor
private final class FakeHelper {
    var state = FanControl.Helper.ready
    var status = FanControlStatus.active
    var isReachable = true
    var replyDelay = Duration.zero
    var received: [FanPolicy] = []
    var disconnects = 0

    var client: FanHelperClient {
        FanHelperClient(
            state: { self.state }, conflictingApp: { nil },
            install: { self.state = .ready }, uninstall: { self.state = .missing },
            apply: { policy in
                self.received.append(policy)
                try? await Task.sleep(for: self.replyDelay)
                guard self.isReachable else { throw CancellationError() }
                return policy.mode == .automatic ? .automatic : self.status
            },
            disconnect: { self.disconnects += 1 }
        )
    }
}

@MainActor
struct FanControlTests {
    private let helper = FakeHelper()
    private let fixed = FanPolicy(mode: .fixed)

    private func wait(until condition: () -> Bool) async -> Bool {
        for _ in 0..<500 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return false
    }

    @Test func automaticNeverContactsTheHelper() async throws {
        let control = FanControl(service: helper.client)
        control.update(FanPolicy(fixedLevel: 0.9))
        try await Task.sleep(for: .milliseconds(200))
        #expect(helper.received.isEmpty)
    }

    @Test func goingBackToAutomaticReleasesAndDisconnects() async {
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { control.status == .active })
        control.update(FanPolicy())
        #expect(await wait { control.status == .automatic && helper.disconnects == 1 })
        #expect(helper.received.last == FanPolicy())
    }

    @Test func automaticReachesTheHelperWhileItIsStillTakingOver() async {
        helper.status = .starting
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { control.status == .starting })
        control.update(FanPolicy())
        #expect(await wait { helper.received.last == FanPolicy() && control.status == .automatic })
    }

    @Test func automaticReachesTheHelperBeforeTheFirstReply() async {
        helper.replyDelay = .milliseconds(150)
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { helper.received == [fixed] })
        control.update(FanPolicy())
        #expect(await wait { helper.received.last == FanPolicy() && helper.disconnects == 1 })
    }

    @Test func sleepReleasesAndWakingRestores() async {
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { control.status == .active })
        control.suspend()
        #expect(await wait { control.status == .automatic })
        control.resume()
        #expect(await wait { control.status == .active })
    }

    @Test func waitsForTheHelperToBeInstalled() async {
        helper.state = .missing
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(helper.received.isEmpty)
        control.install()
        #expect(await wait { control.status == .active })
        control.uninstall()
        #expect(control.status == .automatic)
        #expect(control.helper == .missing)
    }

    @Test func fullBlastRunsAtFullSpeedAndThenRestoresThePolicy() async {
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { helper.received.last == fixed })
        control.isFullBlast = true
        #expect(await wait { helper.received.last == FanPolicy(mode: .fixed, fixedLevel: 1) })
        control.isFullBlast = false
        #expect(await wait { helper.received.last == fixed })
    }

    @Test func fullBlastFromAutomaticGivesTheFansBack() async {
        let control = FanControl(service: helper.client)
        control.isFullBlast = true
        #expect(await wait { control.status == .active })
        control.isFullBlast = false
        #expect(await wait { control.status == .automatic && helper.disconnects == 1 })
    }

    @Test func choosingAModeEndsFullBlast() async {
        let control = FanControl(service: helper.client)
        control.isFullBlast = true
        control.update(fixed)
        #expect(!control.isFullBlast)
        #expect(await wait { helper.received.last == fixed })
    }

    @Test func anOutdatedHelperIsDisconnected() async {
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { control.status == .active })
        helper.state = .outdated
        control.refresh()
        #expect(helper.disconnects == 1)
        #expect(control.status == .automatic)
    }

    @Test func reportsAnUnreachableHelper() async {
        helper.isReachable = false
        let control = FanControl(service: helper.client)
        control.update(fixed)
        #expect(await wait { control.isUnreachable })
    }

    @Test func isOfferedOnlyWithAMeasuredTemperature() {
        let missing = FanControl(service: .fixed(.missing))
        var sensors = SensorReading(cpuTemperature: 50, gpuTemperature: 45)
        #expect(missing.isOffered(for: sensors))
        sensors.estimatedTemperatures = [.gpu]
        #expect(missing.isOffered(for: sensors))
        sensors.estimatedTemperatures = [.cpu]
        #expect(!missing.isOffered(for: sensors))
        #expect(!missing.isOffered(for: SensorReading()) && !missing.isOffered(for: nil))
        #expect(FanControl(service: .fixed(.ready)).isOffered(for: sensors))
    }
}
