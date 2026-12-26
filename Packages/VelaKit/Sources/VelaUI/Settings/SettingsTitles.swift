import Foundation
import VelaCore

extension Appearance {
    var title: LocalizedStringResource {
        switch self {
        case .system: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}

extension TemperatureUnit {
    var title: LocalizedStringResource {
        switch self {
        case .celsius: "Celsius (°C)"
        case .fahrenheit: "Fahrenheit (°F)"
        case .kelvin: "Kelvin (K)"
        }
    }
}

extension MenuBarLayout {
    var title: LocalizedStringResource {
        switch self {
        case .compact: "Two lines"
        case .singleLine: "One line"
        }
    }
}

extension MenuBarFont {
    var title: LocalizedStringResource {
        switch self {
        case .standard: "Standard"
        case .monospaced: "Monospaced"
        }
    }
}
