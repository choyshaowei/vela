import VelaCore
import VelaSystem

/// Reads the Mac from inside the sandboxed widget extension, which cannot share data with the app.
/// Temperatures are left out, because the sandbox can block the sensor that the app uses.
struct LiveSource: Sendable {
    func cpu() async -> CPUReading? {
        await CPUReader().read()
    }

    func memory() async -> MemoryReading? {
        await MemoryReader().read()
    }

    func battery() async -> BatteryReading? {
        await BatteryReader().read()
    }

    /// Reads twice, because a rate is the change between two samples.
    func network() async -> NetworkReading? {
        let reader = NetworkReader()
        _ = await reader.read(interface: nil)
        try? await Task.sleep(for: .seconds(1))
        return await reader.read(interface: nil)
    }
}
