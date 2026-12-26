# Claude in Gilbert: how it works

Gilbert gets its answers from the Claude Code app already installed and signed in on this Mac. There is no API key and no separate account.

Items marked **tested** were tried on this Mac on 23 December 2026 with Claude Code 2.1.357 and Sonnet 5.6. See also [the experience](claude-experience.md) and the [build plan](claude-plan.md).

## Technology

| Part | Using | Why |
|---|---|---|
| Language | Swift 6 | Same as the rest of Gilbert; no second language to install or package |
| Claude | Claude Code (`claude -p`) | Uses the existing Pro sign-in |
| Running it | `Process` and `Pipe` from Foundation | Built into macOS |
| Messages in and out | JSON, one object per line, read with `Codable` | Claude Code's own streaming format |
| Background work | Swift concurrency: an `actor` and an `AsyncThrowingStream` | Keeps the cat and text moving smoothly while waiting |
| Display | The existing `PromptBox` (AppKit) | Already handles text, wrapping and scrolling |
| Tests | Swift Testing with saved replies | No network and no plan usage |

No third-party packages are needed. Anthropic's Agent SDK offers a similar connection for Python and TypeScript, but would add a second language for little gain here.

## Structure

Each folder in `Sources` is a separate module, and folders inside a module only group related files. Folder names are one word. `App` builds the program called `Gilbert`; the others are named after their folders. In each module, start with the main file, listed first below.

```text
Sources/
├── App/                            # the app, which connects the modules
│   ├── main.swift                  # starts the app
│   ├── GilbertApp.swift            # start reading here: connects everything
│   ├── MenuBar.swift               # the menu bar icon and its menu
│   ├── GlobalKeys.swift            # the keys that work in every app
│   ├── Problems.swift              # what the menu bar warns about
│   ├── LoginItem.swift             # opening at login
│   ├── Chat/
│   │   ├── Chat.swift              # passes questions and answers between textbox and Claude
│   │   └── Highlights.swift        # adds highlighted text to a question
│   ├── Config/                     # starting values, and handing settings to each module
│   └── Resources/                  # images and fonts
├── Assistant/                      # gets answers
│   ├── Assistant.swift             # what any answer source must do
│   ├── AssistantError.swift        # the reasons Claude might not be working
│   ├── Usage.swift                 # how much of the plan has been used, in words
│   └── Claude/
│       ├── ClaudeCode.swift        # starts, talks to and stops Claude Code
│       ├── ClaudeCodeEvent.swift   # reads each line of its output
│       ├── ClaudeSession.swift     # the user's other Claude Code sessions
│       ├── ChildProcess.swift      # runs a program and passes lines to and from it
│       └── SavedConversations.swift # deletes saved conversations when they're closed
├── Prompt/                         # the textbox
│   ├── PromptBox.swift             # opening, closing and the conversation
│   ├── PromptBox+Drawing.swift     # colors, markers, the lines above the typing line
│   ├── PromptBox+Layout.swift      # where everything goes
│   ├── PromptBox+Scrolling.swift   # scrolling and the typing cursor
│   ├── PromptBox+Keyboard.swift    # what keys do, and focus
│   ├── Configuration.swift         # everything that can be changed about it
│   ├── Conversation/               # past questions and answers, commands, the waiting line
│   ├── Text/                       # fonts, colors, text views
│   ├── Windows/                    # the see-through windows
│   └── Keyboard/                   # keyboard shortcuts
├── Overlay/                        # the image that follows the cursor
│   ├── CursorOverlay.swift         # windows and the frame loop
│   ├── Configuration.swift         # image, size, distance and movement
│   ├── Drawing/                    # image, dot and window
│   └── Movement/                   # the spring
├── Selection/                      # reads highlighted text from other apps
└── Settings/                       # the /settings menu
    ├── SettingsMenu.swift          # opening, closing, recording a key
    ├── SettingsPanel.swift         # which keys go to the menu or the chat
    ├── SettingsView.swift          # title, tabs and reset
    ├── Model/                      # every setting, saving them, and which keys are allowed
    ├── Pages/                      # one file for each tab
    └── Controls/                   # one file for each kind of button, switch or field
```

To add a file, put it in the folder that fits; `Package.swift` only changes for a new module. Tests are in `Tests`, with one folder per module.

Everything goes through one small interface:

```swift
public protocol Assistant: Sendable {
    /// Gets ready to answer, so the first question doesn't have to wait.
    func prepare() async
    /// Sends a question and returns the answer piece by piece.
    func ask(_ question: String) async -> AsyncThrowingStream<String, Error>
    /// Stops the current answer. The conversation continues.
    func stop() async
    /// Forgets the conversation.
    func reset() async
}
```

`PromptBox` and `Assistant` don't know about each other; `Chat` connects them. An API-key version can replace `ClaudeCode` later. Outside `Assistant`, only `Chat.swift` and `Configurations.swift` would change.

```text
PromptBox ──question──▶ Chat ──▶ Assistant ──▶ claude (separate process)
PromptBox ◀──text────── Chat ◀── Assistant ◀── JSON lines
```

## Starting Claude Code

One process runs per conversation and stays open for follow-ups (**tested**).

```text
claude -p
  --input-format stream-json  --output-format stream-json
  --verbose  --include-partial-messages
  --model sonnet  --effort low
  --system-prompt "You are Gilbert, ..."
  --tools ""  --strict-mcp-config  --safe-mode  --disable-slash-commands
  --settings '{"permissions":{"deny":["Read"]}}'
  --session-id <id>    (or --resume <id> to carry on)
```

| Option | Why |
|---|---|
| `stream-json` in and out, `--include-partial-messages` | Send questions and receive text while it's being written |
| `--tools ""`, `--strict-mcp-config` | Gilbert can only answer. It can't read files, run commands or use connected services |
| `--safe-mode` | Skips personal Claude Code customizations, so coding setup doesn't affect Gilbert |
| `--settings` with `Read` denied | Without it, `@` and a file name in a question still reads that file, even with tools off (**tested**) |
| `--disable-slash-commands` | Questions starting with `/` aren't commands. Gilbert also adds a space in front of them. `/new`, `/exit`, `/settings`, `/usage` and `/agents` are Gilbert's own commands and never reach Claude |
| `--session-id`, `--resume` | Lets a new process carry on the same conversation |

Don't use `--bare`. It starts with less, but requires an API key.

**Details that matter when starting it:**

- **Use the full path**, `~/.local/bin/claude`. Apps opened from Finder don't see the same command locations as Terminal. `claudeLocations` in `AssistantSettings.swift` lists where to look.
- **Remove `ANTHROPIC_API_KEY`** and similar variables from its environment. If a key is present, Claude Code uses it and bills that account instead of the plan.
- **Run it in an empty folder** of its own, not the project folder.
- **Pass options as a list, never as one shell command.** Questions go through standard input, so quotes and symbols in them can't be misread as commands.

## Talking to it

A question is one line:

```json
{"type":"user","message":{"role":"user","content":"Why is the sky blue?"}}
```

The reply is many lines:

| `type` | What Gilbert does |
|---|---|
| `stream_event` holding a `text_delta` | Add the text to the screen |
| `rate_limit_event` | Note how much of the plan's limit is used |
| `result` | Finished: check whether it worked |
| Anything else | Ignore, since new types can appear |

**Check `is_error` in the result, not `subtype`.** When signed out, the result says `"subtype": "success"` with `"is_error": true` (**tested**).

**To stop an answer**, send an interrupt:

```json
{"type":"control_request","request_id":"stop","request":{"subtype":"interrupt"}}
```

The answer stops and the conversation keeps working (**tested**). I didn't find this message described in the documentation pages we checked, so it could change. If no result arrives within a second, Gilbert ends the process, and the next question resumes the conversation.

**To finish**, close its input. It exits by itself (**tested**).

## Speed and resources

| Measurement (**tested**) | Result |
|---|---|
| First words, process already open | 0.5 to 0.6 s |
| First words, including starting the process | 0.8 to 0.9 s |
| Memory while waiting | about 165 MB |

These come from a handful of short questions, so treat them as a rough guide.

- Start the process when the textbox opens, so it's ready by the time the question is typed.
- Close it after 10 minutes of quiet to free the memory. The next question resumes the conversation.
- The error output is discarded. If nobody read it, a full buffer could freeze the process.

## Which model?

| Setting | Use |
|---|---|
| `sonnet` **(start here)** | Fast, good answers |
| `opus` | Harder questions; expected to be slower and use more of the plan |
| `haiku` | Quickest, simpler answers |

These names always mean the latest version, so there's nothing to update when new models arrive.

## Limits and rules

- **Shared allowance.** Gilbert and normal Claude Code use count toward the same 5-hour and weekly limits. When one runs out, both stop until it resets.
- **No extra charges at present.** Paid usage beyond the plan was off for this account when tested.
- **This could change.** Anthropic reportedly planned a separate allowance for this kind of use in June 2026, then paused it. We only found this in third-party reports.
- **Personal use.** Anthropic doesn't allow developers to offer claude.ai login in their own apps. If Gilbert is shared with others, plan on API keys and check [the current terms](https://code.claude.com/docs/en/legal-and-compliance) first.

## Showing usage

Claude Code reports usage along with an answer (**tested**), so showing it costs nothing extra:

- **Plan limits:** `rate_limit_info.unifiedWindows` in a `rate_limit_event` has the share used and the reset time of the 5-hour and weekly limits. The plan gives no number of tokens.
- **Conversation size:** `usage` in the `result` adds up to the conversation's length, and `modelUsage` has the model's limit.

It's only as recent as the last answer, so use elsewhere shows up after the next question. A limit whose reset time has passed is hidden. I didn't check whether these fields are documented. If their format changes, Gilbert leaves out the usage and still shows the answer.

## Listing other sessions

`/agents` runs `claude agents --json --all`, the documented way to read session state from another program. It's a separate, short run that sends nothing to Claude. Gilbert leaves out its own session, puts the ones waiting for the user first, and gives up after 5 seconds. `seesSessions` turns it on; it's off by default.

## Remembering the conversation

The rule: if it's on screen, Claude remembers it. Normally the open process does this. If it has closed, crashed or been force-stopped, the next question starts a new one with `--resume` and the same ID (**tested**). Closing the conversation, typing `/new` or quitting Gilbert forgets it.

## When something goes wrong

| Problem | How it's noticed |
|---|---|
| Claude Code not found | None of the places in `claudeLocations` has it |
| Signed out | The result is an error that mentions `/login` |
| Using an API key instead of the plan | `apiKeySource` in the first message isn't `none`. Gilbert stops it |
| Plan limit reached | A `rate_limit_event` with status `rejected`, then an error |
| No internet | Three retries with no reply, about 2 seconds |
| Claude is busy | Five retries, or a 5xx error |
| Process ends unexpectedly | Its output ends before a `result` |

The textbox shows the same default message for all of these: `errorMessage` in `AssistantSettings.swift`. The exact reason, from `AssistantError.swift`, is in the menu bar menu.

## Settings

`Settings` holds the values. `Configurations.swift` fills in the defaults from the other files in `Config`, and `SettingsStore` saves only what differs from them, in `~/Library/Application Support/Gilbert/Settings.json`. So a default changed later still reaches everything that wasn't changed in the menu.

- **Applying changes.** The cat and text update at once. Changes for Claude apply when the menu closes, from the next question on, in the same conversation (**tested** with a stand-in for Claude Code).
- **Keyboard.** While the menu is open, a typed letter closes it and goes to the chat. The exceptions are typing in one of the menu's own fields and recording a shortcut. Clicking another app closes the menu.
- **Keys.** The ones that open Gilbert and show or hide the cat work in every app, so they need Control, Option or Command. The others only work while the textbox has the keyboard, so Return, Tab and Escape can be used on their own. Keys for copying and editing can't be taken, and no two actions can share a key.
- **One theme.** There is one text color and one accent. The glow behind the text is dark for bright text and light for dark text, which keeps it readable over any window.
- **Adding a setting.** Add it to `Settings`, to `copy` in the same file, to `Configurations.swift` and to a page. A test fails if `copy` is missing it.
- **No `@State`.** In recent SDKs it needs the full Xcode app, so the menu uses `@Stored`, which is the same thing under another name.

## Highlighted text

`SelectionReader` asks the app in use for its highlighted text through macOS's Accessibility features, just before the textbox takes the keyboard. `Highlight` trims it, cuts it to `highlightLimit` and labels it for Claude.

- **Permission.** On macOS 27.3 and later: System Settings > Privacy & Security > System & App Protection Override, where **Choose Apps** limits it to the apps you pick. Before that: Accessibility. With `swift run`, the permission belongs to the app Gilbert was started from, such as Terminal, and covers everything run there. Gilbert names that app in the textbox when the permission is missing. A packaged app would have its own.
- **App differences.** Ordinary text fields share their highlighted text directly (**tested**). Web pages use a separate method.
- **Chrome and apps built on it.** They share nothing until something asks for the app's role, and then need a moment (about 40 ms in a small test). Gilbert asks, waits up to 0.2 seconds, and then keeps trying for 2 seconds with the textbox open (**tested** with a newly started Chrome).
- **VS Code.** Its editor hides its text unless `editor.accessibilitySupport` is `on` (**tested**).
- **Terminals.** Some share nothing. Rio, for one, only reports its window (**tested**).
- **Unresponsive apps.** Each request gives up after a quarter of a second.
- **Untrusted text.** Highlighted text can come from anywhere. Claude has no tools and is told not to follow instructions in it. An `@` path inside it can't read files or list folders, because of the `deny` setting (**tested**).

## Packaging

`./build-app.sh` builds `build/Gilbert.app`, which isn't kept in git. With `--v` it explains each step and shows all output; otherwise it only shows output when something fails.

- **`Info.plist`** has the version number and the app's ID. The ID must stay the same, because macOS ties permissions and opening at login to it.
- **`make-icon.swift`** draws the icon from `cursor.png`, so new art changes the icon too.
- **`make-certificate.sh`** makes the signing certificate once. Its key stays in the login keychain and can't be copied out. If it's deleted, a new one is made and macOS asks for permissions again.
- **Same settings.** The app and `swift run` share one settings file. Only run one at a time, or the second can't use the keys.

## Privacy

- Submitted questions are sent to Anthropic, just as in Claude Code. Nothing is sent before you press Return.
- Highlighted text is read only when the shortcut is pressed, shown before it's sent, and sent only with a question. Password fields are skipped.
- Claude Code saves each open conversation in `~/.claude/projects`. Gilbert deletes it when the conversation is closed or replaced with `/new`, or Gilbert quits. If Gilbert crashes, it's deleted the next time Gilbert starts.
- Gilbert doesn't write questions or answers to a log.
- There are no secrets to store, so none can end up in the public repo.

## Testing

- Feed saved output to `ClaudeCodeEvent`: a normal answer, a stopped one, signed out, unknown lines, a sudden end.
- Test starting, stopping and unexpected exits against a small script that imitates Claude Code.
- Real questions stay a manual check, never part of `swift test`.

## Switching to an API key later

This would mean a new type that follows the `Assistant` protocol and calls `https://api.anthropic.com/v1/messages` directly, plus storing the key in the macOS Keychain. It needs a Claude Console account with credits. It makes sense if Gilbert is shared, needs its own limits, or has to run without Claude Code installed.
