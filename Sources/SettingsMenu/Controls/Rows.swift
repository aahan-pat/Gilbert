import SwiftUI

/// A label on the left and a control on the right.
struct Row<Control: View>: View {
    let label: String
    @ViewBuilder let control: Control
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 8) {
            Text(label).foregroundStyle(theme.ink)
            Spacer(minLength: 8)
            control
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// A label above a wide control.
struct Labeled<Control: View>: View {
    let label: String
    let control: Control
    @Environment(\.theme) private var theme

    init(_ label: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.control = control()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).foregroundStyle(theme.ink)
            control
        }
    }
}
