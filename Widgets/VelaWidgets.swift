import SwiftUI
import WidgetKit

@main
struct VelaWidgets: WidgetBundle {
    var body: some Widget {
        CPUWidget()
        MemoryWidget()
        BatteryWidget()
        NetworkWidget()
    }
}
