import Darwin

/// The Apple chip in this Mac. Sensor names change with every generation and often with the tier too.
struct Chip: Equatable, Sendable {
    enum Generation: String, Sendable {
        case a18 = "A18", m1 = "M1", m2 = "M2", m3 = "M3", m4 = "M4", m5 = "M5", m6 = "M6"
    }

    enum Tier: String, Sendable {
        case base = "", pro = "Pro", max = "Max", ultra = "Ultra"
    }

    let generation: Generation
    let tier: Tier

    init(_ generation: Generation, _ tier: Tier) {
        self.generation = generation
        self.tier = tier
    }

    /// Parses names like "Apple M3 Max" and returns nil for chips Vela does not know yet.
    init?(brand: String) {
        let words = brand.split(separator: " ").map(String.init)
        guard (2...3).contains(words.count), words[0] == "Apple",
              let generation = Generation(rawValue: words[1]),
              let tier = Tier(rawValue: words.count == 3 ? words[2] : "")
        else { return nil }
        self.init(generation, tier)
    }

    static var current: Chip? {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var name = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &name, &size, nil, 0) == 0 else { return nil }
        return Chip(brand: String(decoding: name.prefix { $0 != 0 }, as: UTF8.self))
    }
}
