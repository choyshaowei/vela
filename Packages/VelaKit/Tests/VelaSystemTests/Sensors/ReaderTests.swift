import Foundation
import Testing
@testable import VelaSystem

struct ReaderTests {
    @Test func gpuUsageIsAFraction() {
        #expect(GPUReader.share("Device", in: ["Device Utilization %": NSNumber(value: 37)]) == 0.37)
        #expect(GPUReader.share("Device", in: ["Device Utilization %": NSNumber(value: 140)]) == 1)
        #expect(GPUReader.share("Device", in: ["Device Utilization %": NSNumber(value: -5)]) == 0)
        #expect(GPUReader.share("Device", in: ["Renderer Utilization %": NSNumber(value: 37)]) == nil)
        #expect(GPUReader.share("Device", in: [:]) == nil)
    }

    @Test func aZeroFromABusyGPUIsReplaced() {
        #expect(GPUReader.corrected(0, active: 0.9) == 0.9)
        #expect(GPUReader.corrected(0, active: 0.05) == 0)
        #expect(GPUReader.corrected(0.4, active: 0.9) == 0.4)
        #expect(GPUReader.corrected(0, active: nil) == 0)
    }

    @Test(.enabled(if: SMCConnection()?.sensor("PSTR") != nil, "This Mac has no readable SMC"))
    func readsThisMac() async throws {
        let reading = try #require(await SensorReader().read())
        let cpu = try #require(reading.cpuTemperature)
        #expect(Temperature.isPlausible(cpu))
        #expect(reading.systemPower.map { $0 < 1_000 } ?? true)
        for fan in reading.fans {
            #expect((0..<20_000).contains(fan.speed))
        }
    }
}
