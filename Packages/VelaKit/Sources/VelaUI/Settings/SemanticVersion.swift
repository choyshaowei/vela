/// A version such as `2.1.0-beta.1`, ordered by the rules of semver.org.
struct SemanticVersion: Comparable, CustomStringConvertible {
    private var numbers: [Int]
    private var prerelease: [Substring]

    /// Accepts a leading "v" and one to three numbers, and ignores build metadata.
    init?(_ text: String) {
        let version = text.drop { $0 == "v" || $0 == "V" }.prefix { $0 != "+" }
        let parts = version.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let core = parts[0].split(separator: ".", omittingEmptySubsequences: false)
        let numbers = core.compactMap { $0.allSatisfy(\.isNumber) ? Int($0) : nil }
        guard numbers.count == core.count, (1...3).contains(numbers.count) else { return nil }
        self.numbers = numbers + Array(repeating: 0, count: 3 - numbers.count)
        prerelease = parts.count > 1 ? parts[1].split(separator: ".") : []
    }

    var description: String {
        let core = numbers.map(String.init).joined(separator: ".")
        return prerelease.isEmpty ? core : core + "-" + prerelease.joined(separator: ".")
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        guard lhs.numbers == rhs.numbers else { return lhs.numbers.lexicographicallyPrecedes(rhs.numbers) }
        guard !lhs.prerelease.isEmpty, !rhs.prerelease.isEmpty else {
            return !lhs.prerelease.isEmpty && rhs.prerelease.isEmpty
        }
        for (left, right) in zip(lhs.prerelease, rhs.prerelease) where left != right {
            return precedes(left, right)
        }
        return lhs.prerelease.count < rhs.prerelease.count
    }

    /// Numbers compare by value and come before words.
    private static func precedes(_ left: Substring, _ right: Substring) -> Bool {
        switch (Int(left), Int(right)) {
        case let (left?, right?): left < right
        case (_?, nil): true
        case (nil, _?): false
        case (nil, nil): left < right
        }
    }
}
