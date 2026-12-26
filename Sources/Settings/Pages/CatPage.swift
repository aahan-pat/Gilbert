import SwiftUI

struct CatPage: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        Row(label: "Show cat") {
            PixelSwitch(label: "Show cat", isOn: $store.settings.showsImage)
        }
        Row(label: "Size") {
            PixelStepper(value: $store.settings.imageScale, range: 0.5...5, step: 0.25) {
                "\($0.formatted())x"
            }
        }
        Row(label: "Keep pixels sharp") {
            PixelSwitch(label: "Keep pixels sharp", isOn: $store.settings.isPixelArt)
        }
        Row(label: "Distance across") {
            PixelStepper(value: $store.settings.distanceRight, range: 0...120, step: 2)
        }
        Row(label: "Distance down") {
            PixelStepper(value: $store.settings.distanceBelow, range: 0...120, step: 2)
        }
        Row(label: "Speed") {
            PixelStepper(value: $store.settings.chaseSpeed, range: 25...800, step: 25)
        }
        Row(label: "Steadiness") {
            PixelStepper(value: $store.settings.steadiness, range: 4...60, step: 2)
        }
        if let opensAtLogin = store.opensAtLogin {
            Row(label: "Open at login") {
                PixelSwitch(
                    label: "Open at login",
                    isOn: Binding(get: { opensAtLogin }, set: { store.onOpensAtLogin?($0) }))
            }
        }
    }
}
