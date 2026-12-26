/// The SMC keys for live core temperatures. The M3 Max keys were measured for Vela and assumed for the M3 Ultra.
/// The others come from Stats, see THIRD_PARTY_NOTICES.md.
struct TemperatureKeys: Equatable, Sendable {
    var cpu: [String]
    var gpu: [String]
    var memory: [String] = []

    /// Returns nil when no key has been confirmed for the chip. Keys missing on a given Mac are skipped later.
    init?(chip: Chip) {
        switch (chip.generation, chip.tier) {
        case (.a18, .pro):
            cpu = Self.keys("Te", "05 0S") + Self.keys("Tp", "05 0D")
            gpu = Self.keys("Tg", "05 0D 0L 0e")
        case (.m1, _):
            cpu = Self.keys("Tp", "09 0T 01 05 0D 0H 0L 0P 0X 0b")
            gpu = Self.keys("Tg", "05 0D 0L 0T")
            memory = Self.keys("Tm", "02 06 08 09")
        case (.m2, _):
            cpu = Self.keys("Tp", "1h 1t 1p 1l 01 05 09 0D 0X 0b 0f 0j")
            gpu = Self.keys("Tg", "0f 0j")
        case (.m3, .max), (.m3, .ultra):
            cpu = Self.keys("Te", "05 0L")
                + Self.keys("Tp", "05 0D 0L 0S 0V 0b 0h 0n 17 1F 1J 1R 1h 1p 1y 26 2A 2I 2Q 2Y 2s 30 34 3C")
            gpu = Self.keys("Tg", "01 05 0z 22 2I 34 3K 3y")
        case (.m3, _):
            cpu = Self.keys("Te", "05 0L 0P 0S") + Self.keys("Tf", "04 09 0A 0B 0D 0E 44 49 4A 4B 4D 4E")
            gpu = Self.keys("Tf", "14 18 19 1A 24 28 29 2A")
        case (.m4, .base), (.m4, .pro), (.m4, .max):
            cpu = Self.keys("Te", "05 0S 09 0H") + Self.keys("Tp", "01 05 09 0D 0V 0Y 0b 0e")
            gpu = Self.keys("Tg", chip.tier == .base ? "0G 0H" : "1U 1k") + Self.keys("Tg", "0K 0L 0d 0e 0j 0k")
            memory = Self.keys("Tm", "0p 1p 2p")
        case (.m5, _):
            cpu = Self.keys("Tp", "00 04 08 0C 0G 0K 0O 0R 0U 0X 0a 0d 0g 0j 0m 0p 0u 0y")
            gpu = Self.keys("Tg", "0U 0X 0d 0g 0j 1Y 1c 1g")
        case (.m6, .base), (.m6, .pro), (.m6, .max):
            cpu = Self.keys("Tp", "0j 0g 09 07 0m 0L 0I 0d 0E 0G 0b 05") + Self.keys("Te", "07 08 09 0c 0h 0i")
            gpu = Self.keys("Tg", "1e 0d 0c 0b 1c 1d 07 1f 09 0a 1g 1h")
        default:
            return nil
        }
    }

    private static func keys(_ prefix: String, _ suffixes: String) -> [String] {
        suffixes.split(separator: " ").map { prefix + $0 }
    }
}
