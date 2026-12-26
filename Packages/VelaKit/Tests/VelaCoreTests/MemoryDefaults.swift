import Foundation
import Synchronization

/// Keeps values in memory, so tests never read or write the preferences of the person running them.
final class MemoryDefaults: UserDefaults {
    private let values = Mutex<[String: Data]>([:])

    convenience init(_ saved: [String: String]) {
        self.init()
        for (key, json) in saved {
            set(Data(json.utf8), forKey: key)
        }
    }

    override func data(forKey key: String) -> Data? {
        values.withLock { $0[key] }
    }

    override func set(_ value: Any?, forKey key: String) {
        let data = value as? Data
        values.withLock { $0[key] = data }
    }
}
