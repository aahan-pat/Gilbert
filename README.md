# Gilbert

<img src="docs/images/gilbert.png" width="184" alt="Gilbert, a small white pixel art cat, asleep">

Gilbert is a small pixel cat that follows your cursor on macOS. Press a shortcut to ask it something, and Claude's answer appears beside your cursor, with no window around it.

- **Quick questions.** Press `Option + Tab`, type, and press Return. Follow-ups work too.
- **Highlighted text.** Highlight something in another app first, and it goes along with your question.
- **Your own Claude Code.** Gilbert uses the Claude Code app already on your Mac and its sign-in, so there's no API key to set up.
- **Answers only.** Claude can't open files, run commands or search the web from Gilbert.

Gilbert is a personal project and still in development. For now it runs from Terminal rather than as a packaged app.

## What you need

- macOS 14 or later
- Apple's Command Line Tools with Swift 6: `xcode-select --install`
- [Claude Code](https://code.claude.com/docs/en/overview), installed and signed in with a Claude plan

Questions count toward your plan's usual limits. After each answer, a small line shows how much of the 5-hour and weekly limits you've used, including anything you've used elsewhere. It turns orange from 80%. You can hide it under **Chat** in the settings.

## Run it

```sh
git clone https://github.com/aahan-pat/Gilbert.git
cd Gilbert
swift run CursorOverlayDemo
```

The first run takes longer because it builds everything. The cat then appears beside your cursor, and an icon appears in the menu bar. To quit, use that icon or press `Control + C` in Terminal.

## Use it

| To do this | Do this |
|---|---|
| Open or hide the textbox | `Option + Tab` |
| Show or hide the cat | `` Option + ` `` (the key above Tab) |
| Send a question | Return |
| Stop an answer | Escape |
| Close and forget the conversation | Escape again, or `/exit` |
| Start a new conversation | `/new` or `Cmd + N` |
| Change settings | `/settings` or `Cmd + ,` |
| Copy the latest answer | `Cmd + C` |
| See how much of your plan you've used | `/usage` |
| Leave out highlighted text | Delete, before typing anything |

Commands turn blue once you've typed them in full, so you can tell they won't be sent to Claude.

Most of these keys can be changed under **Keys** in the settings.

## Highlighted text

This needs a macOS permission, which belongs to the app you start Gilbert from, such as Terminal. Without it, everything else still works.

- **macOS 27.3 or later:** go to System Settings > Privacy & Security > System & App Protection Override and add that app. Use **Choose Apps** to pick only the apps Gilbert should read from.
- **Earlier versions:** turn that app on in System Settings > Privacy & Security > Accessibility.

Then restart Gilbert.

This permission is powerful: anything else you run from that app can also read and control the apps you allow. To do without it, turn off **Use highlighted text** in `/settings`.

It works in Chrome and Notes. In VS Code, first set `editor.accessibilitySupport` to `on` in its settings. Some apps, including some terminals, don't share their highlighted text at all.

**Not working?** Follow the steps in [Highlighted text isn't working](docs/highlighted-text.md).

## Settings

Type `/settings` in the chat, or choose Settings from the menu bar icon. The menu opens in the bottom right corner, and changes show straight away. Start typing to close it and go back to the chat.

You can change the cat, text, colors, symbols, keys, Claude model and personality. Your changes are saved in `~/Library/Application Support/Gilbert`.

The starting values, and a few settings that aren't in the menu, are in [`Sources/CursorOverlayDemo/Config`](Sources/CursorOverlayDemo/Config). Anything you've changed in the menu is used instead of the value there.

| File | What's in it |
|---|---|
| `ImageSettings.swift` | The image, its size and how it moves |
| `TextSettings.swift` | Font, colors, symbols and keys |
| `AssistantSettings.swift` | Claude model, personality, highlighted text and the error message |

To use your own image, put it in `Sources/CursorOverlayDemo/Resources/img` and set `imageFile` in `ImageSettings.swift`. To add a font, put it in `Sources/CursorOverlayDemo/Resources/font` and run Gilbert again. It then appears in the menu.

## Privacy

- Your question and any highlighted text shown above it go to Anthropic through Claude Code, only when you press Return.
- Claude Code saves a conversation on your Mac while it's open. Gilbert deletes it when you close the conversation or quit.
- Gilbert removes API keys from Claude Code's environment, and stops if Claude Code is using one anyway, to avoid extra charges.

## If something goes wrong

- **"Claude isn't working right now."** The reason is printed in Terminal. If you're signed out, run `claude` and type `/login`.
- **The shortcut does nothing.** Another app or another copy of Gilbert may be using it. Choose Settings from the menu bar icon and pick a new one under Keys. The AltTab app, for example, also uses `Option + Tab`.
- **Claude Code isn't found.** Run `which claude` and add the result to `claudeLocations` in `AssistantSettings.swift`.

## Code

Gilbert is written in Swift with AppKit and has no third-party packages.

| Folder in `Sources` | What it does |
|---|---|
| `CursorOverlay` | Draws the image that follows the cursor |
| `PromptBox` | The textbox, conversation and keyboard shortcut |
| `Assistant` | Runs Claude Code and reads its answers |
| `SelectedText` | Reads highlighted text from other apps |
| `SettingsMenu` | The `/settings` menu, and saving your changes |
| `CursorOverlayDemo` | The app that puts these together, with its starting settings |

Inside each one, files are grouped into folders by what they do. The [structure section](docs/claude-technical.md#structure) shows them all.

Run the tests with:

```sh
swift test
```

If you only have the Command Line Tools and that fails, use:

```sh
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

The [`docs`](docs) folder has more: the [build plan](docs/claude-plan.md), [how it should feel](docs/claude-experience.md) and [how it works](docs/claude-technical.md).

## Fonts

- [m5x7](https://managore.itch.io/m5x7) by Daniel Linssen, CC0
- [Tiny5](Sources/CursorOverlayDemo/Resources/font/Tiny5-OFL.txt) and [DotGothic16](Sources/CursorOverlayDemo/Resources/font/DotGothic16-OFL.txt), under the SIL Open Font License
