import SwiftUI
import VelaCore

/// A component's symbol and name, styled like the sidebar of System Settings.
struct ComponentLabel: View {
    let component: Component

    var body: some View {
        Label {
            Text(component.title).lineLimit(1).minimumScaleFactor(0.75)
        } icon: {
            Image(systemName: component.symbolName)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(component.tint.gradient, in: .rect(cornerRadius: 5))
        }
    }
}
