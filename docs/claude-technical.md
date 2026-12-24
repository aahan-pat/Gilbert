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

```text
Sources/
├── Assistant/
│   ├── Assistant.swift         # what any answer source must do
│   ├── FakeAssistant.swift     # types out a canned answer
│   ├── ClaudeCode.swift        # starts, talks to and stops Claude Code
│   ├── ClaudeCodeEvent.swift   # reads each line of its output
│   └── AssistantError.swift    # errors with readable messages
├── PromptBox/                  # gains an answer area
├── CursorOverlay/              # unchanged
└── CursorOverlayDemo/
    └── Config/
        └── AssistantSettings.swift   # model, effort, instructions
```

Everything goes through one small interface:

```swift
public protocol Assistant: Sendable {
    /// Sends a question and returns the answer piece by piece.
    func ask(_ question: String) async -> AsyncThrowingStream<String, Error>
    /// Stops the current answer. The conversation continues.
    func stop() async
    /// Forgets the conversation.
    func reset() async
}
```

`PromptBox` and `Assistant` don't know about each other; the host app connects them. An API-key version can replace `ClaudeCode` later without touching anything else.

```text
PromptBox ──question──▶ host app ──▶ Assistant ──▶ claude (separate process)
PromptBox ◀──text────── host app ◀── Assistant ◀── JSON lines
```

## Starting Claude Code

One process runs per conversation and stays open for follow-ups (**tested**).

```text
claude -p
  --input-format stream-json  --output-format stream-json
  --verbose  --include-partial-messages
  --model sonnet  --effort low
  --system-prompt "You are Gilbert, ..."
  --tools ""  --strict-mcp-config  --safe-mode
  --no-session-persistence
```

| Option | Why |
|---|---|
| `stream-json` in and out, `--include-partial-messages` | Send questions and receive text while it's being written |
| `--tools ""`, `--strict-mcp-config` | Gilbert can only answer. It can't read files, run commands or use connected services |
| `--safe-mode` | Skips personal Claude Code customizations, so coding setup doesn't affect Gilbert |
| `--no-session-persistence` | Doesn't save Gilbert's conversations as Claude Code sessions |

Don't use `--bare`. It starts with less, but requires an API key.

**Details that matter when starting it:**

- **Use the full path**, `~/.local/bin/claude`. Apps opened from Finder don't see the same command locations as Terminal. Make it a setting.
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
{"type":"control_request","request_id":"1","request":{"subtype":"interrupt"}}
```

The answer stops and the conversation keeps working (**tested**). I didn't find this message described in the documentation pages we checked, so it could change. If no result arrives within a second, end the process and start a new conversation.

**To finish**, close its input. It exits by itself (**tested**).

## Speed and resources

| Measurement (**tested**) | Result |
|---|---|
| First words, process already open | 0.5 to 0.6 s |
| First words, including starting the process | 0.8 to 0.9 s |
| Memory while waiting | about 165 MB |

These come from a handful of short questions, so treat them as a rough guide.

- Start the process when the textbox opens, so it's ready by the time the question is typed.
- Close it after about 10 minutes of quiet to free the memory. This also ends the conversation.
- Text can arrive faster than it's worth redrawing. Collect it and update once per frame.
- Read the error output as well as the normal output, or a full buffer can freeze the process.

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

## When something goes wrong

| Problem | What Gilbert says |
|---|---|
| Claude Code not found | "I can't find Claude Code on this Mac." |
| Signed out | "Open Terminal, run claude, then type /login." |
| Plan limit reached | "We've hit the plan limit. Back at 3:30." using the reset time from the event |
| No internet | "I can't reach the internet." |
| Process ends unexpectedly | "Something went wrong. Try again." and start a new process |
| Nothing for 30 seconds | "This is taking a while." Escape still stops it |

The signed-in session on this Mac needs renewing from time to time, so the signed-out message will be seen eventually.

## Privacy

- Submitted questions are sent to Anthropic, just as in Claude Code. Nothing is sent before you press Return.
- Conversations stay in memory and disappear when the process closes.
- Gilbert doesn't write questions or answers to a log.
- There are no secrets to store, so none can end up in the public repo.

## Testing

- Feed saved output to `ClaudeCodeEvent`: a normal answer, a stopped one, signed out, unknown lines, a sudden end.
- Test starting, stopping and unexpected exits against a small script that imitates Claude Code.
- Real questions stay a manual check, never part of `swift test`.

## Switching to an API key later

This would mean a new type that follows the `Assistant` protocol and calls `https://api.anthropic.com/v1/messages` directly, plus storing the key in the macOS Keychain. It needs a Claude Console account with credits. It makes sense if Gilbert is shared, needs its own limits, or has to run without Claude Code installed.
