/// Separates live temperatures from the filler that sleeping cores report.
enum Temperature {
    /// Filler is either exactly 40 or a leftover probe correction of up to about 10 degrees.
    static func isPlausible(_ value: Double) -> Bool {
        value > 12 && value <= 130 && value != 40
    }

    static func highest(_ values: [Double]) -> Double? {
        values.filter(isPlausible).max()
    }

    static func average(_ values: [Double]) -> Double? {
        let live = values.filter(isPlausible)
        return live.isEmpty ? nil : live.reduce(0, +) / Double(live.count)
    }
}
