import SwiftUI

/// The whole menu: a title, tabs, one page of settings and a reset button.
struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    let onClose: () -> Void
    @Stored private var isConfirmingReset = false

    static let size = CGSize(width: 420, height: 440)

    private var theme: Theme { Theme(accent: store.settings.accentColor) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Settings").foregroundStyle(theme.accent)
                Spacer()
                PixelButton(title: "x", spoken: "Close", action: onClose)
            }
            HStack(spacing: 6) {
                ForEach(Settings.Page.allCases, id: \.self) { page in
                    PixelButton(title: page.rawValue, isOn: page == store.page) {
                        store.page = page
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) { page }
                .frame(maxHeight: .infinity, alignment: .top)
            HStack {
                Text("Type to go back to the chat").foregroundStyle(theme.faded)
                Spacer()
                PixelButton(title: isConfirmingReset ? "Sure?" : "Reset \(store.page.rawValue)") {
                    if isConfirmingReset { store.resetPage() }
                    isConfirmingReset.toggle()
                }
            }
        }
        .font(Theme.font)
        .padding(20)
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            PixelBox().fill(theme.accent)
            PixelBox().fill(theme.paper).padding(2)
        }
        .environment(\.theme, theme)
        .onChange(of: store.page) {
            isConfirmingReset = false
            store.recording = nil
            store.shortcutProblem = nil
        }
    }

    @ViewBuilder private var page: some View {
        switch store.page {
        case .cat: CatPage(store: store)
        case .text: TextPage(store: store)
        case .color: ColorPage(store: store)
        case .chat: ChatPage(store: store)
        case .keys: KeysPage(store: store)
        case .claude: ClaudePage(store: store)
        }
    }
}
