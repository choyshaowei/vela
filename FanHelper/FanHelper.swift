import Foundation
import VelaSystem

/// The root helper that changes fan speeds. launchd starts it when Vela connects, and it quits when Vela does.
/// Its arguments come from a launchd file that only root can edit: the service name, then who may connect.
@main
enum FanHelper {
    static func main() {
        let arguments = CommandLine.arguments
        guard arguments.count == 3, let hardware = prepareHardware() else { return }

        let service = FanHelperService(controller: makeController(for: hardware)) { isReleased in
            exit(isReleased ? EXIT_SUCCESS : EXIT_FAILURE)
        }
        let termination = stopOnTermination(service)
        let listener = NSXPCListener(machServiceName: arguments[1])
        listener.setConnectionCodeSigningRequirement(arguments[2])
        listener.delegate = service
        listener.resume()

        Task {
            try? await Task.sleep(for: .seconds(10))
            await service.stopIfIdle()
        }
        withExtendedLifetime((service, listener, termination)) { dispatchMain() }
    }

    /// Gives back fans that a crashed helper left behind. If that fails they run at full speed, and launchd starts
    /// the helper again.
    private static func prepareHardware() -> SMCFanHardware? {
        do {
            guard let hardware = try SMCFanHardware() else { return nil }
            guard hardware.hasLeftovers else { return hardware }
            defer { if hardware.hasLeftovers { try? hardware.setLevel(1) } }
            try hardware.release()
            return hardware
        } catch {
            exit(EXIT_FAILURE)
        }
    }

    private static func makeController(for hardware: sending SMCFanHardware) -> FanController {
        let sensors = SensorReader(estimatesMissing: false)
        return FanController(
            hardware: hardware,
            isUnderPressure: { [.serious, .critical].contains(ProcessInfo.processInfo.thermalState) },
            readSensors: { await sensors.read() }
        )
    }

    /// Gives the fans back before launchd stops the helper, for example when it is updated or the Mac shuts down.
    private static func stopOnTermination(_ service: FanHelperService) -> any DispatchSourceSignal {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM)
        source.setEventHandler {
            Task {
                exit(await service.shutDown() ? EXIT_SUCCESS : EXIT_FAILURE)
            }
        }
        source.resume()
        return source
    }
}
