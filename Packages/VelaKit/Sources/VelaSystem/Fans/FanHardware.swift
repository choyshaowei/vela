/// The fan operations that need root. A protocol so that the safety rules can be tested without real fans.
public protocol FanHardware: AnyObject {
    var isInControl: Bool { get }
    /// Takes all fans over from macOS. Throws `FanControlFailure`, or `CancellationError` when interrupted.
    func takeControl(isolation: isolated (any Actor)?) async throws
    func setLevel(_ level: Double) throws
    /// Returns all fans to macOS. It cannot be cancelled, and succeeds only once the hardware confirms it.
    func release() throws
}
