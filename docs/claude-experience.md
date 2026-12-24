# Claude in Gilbert: the experience

**Goal:** press the shortcut, ask a question, and read Claude's answer beside the cat without leaving what you're doing.

This covers what it should feel like. See also [how it works](claude-technical.md) and the [build plan](claude-plan.md).

## The basic flow

1. Press `Option + Tab` and type a question.
2. Press Return. The question stays visible but dims, and the cat shows it's thinking.
3. The answer appears a few words at a time, in the same pixel font.
4. Type a follow-up, type `/new` to start over, press Escape to close, or type `/exit` to quit Gilbert.

**What has to change:** today the textbox closes on Return, and clicking anywhere closes it too. Both would throw away the answer.

## Where does the answer go?

| Option | Good | Bad |
|---|---|---|
| **Replace the question** | Simplest; uses the space we have | You can't see what you asked |
| **Question above, answer below (recommended)** | Reads like a conversation; follow-ups fit naturally | Needs two text styles and a separate typing line |
| **Speech bubble from the cat** | Most charming | Brings back the background we removed; long answers get awkward |

## Should the answer follow the cursor?

**Decided:** yes, the whole time: while typing, answering and reading. The text and the cat always move together.

The mouse can't reach text that moves with it, so scrolling works from wherever the cursor is, and `Cmd + C` copies the whole answer.

## Keys and clicks

| Action | While answering | After the answer |
|---|---|---|
| **Escape** | Stop the answer, keep what arrived | Close |
| **Return** | Nothing | Send the follow-up |
| **`Cmd + C`** | Copy the selection, or the whole answer if nothing is selected | Same |
| **Click elsewhere** | Keep going, stay visible | Stay visible |
| **Shortcut** | Hide; the answer continues | Hide; press again to bring it back |

## What the cat can do

Claude often pauses to think before the first word. The cat can make that wait feel intentional.

| Moment | Cat |
|---|---|
| Nothing happening | Asleep (the current image) |
| Typing | Awake, ears up |
| Waiting for the first word | Tail flick or blinking dots |
| Answering | Mouth or tail moves |
| Something went wrong | Confused look, plus a short message |

These are ideas for later, with custom art. For now the cat always looks the same.

## Highlighted text

Highlight text in any app, press the shortcut and ask about it. A dimmed line above the question shows what will be sent:

```text
+ "The mitochondria i..." 42 words
> explain this
```

- Press Delete on an empty line to leave it out.
- The same text isn't sent twice in one conversation. Highlight something else and press the shortcut to add it.
- Nothing is sent until you press Return.

## Settings

Typing `/settings` opens a menu in the bottom right corner. The text stops following the cursor and stays in view, so changes can be seen as they're made. The menu and the chat never compete for the keyboard: opening the menu takes it from the chat, and typing gives it back and closes the menu.

## Voice and length

There's room for about 8 lines of roughly 30 letters. Answers should be written for that space:

- Two or three sentences by default, longer only when asked.
- Plain text. Markdown symbols such as `**` and `#` would show up literally.
- A light personality: friendly and brief, without cat puns in every answer.

The instructions sent to Claude are in `Config/AssistantSettings.swift`.

m5x7 only covers a limited set of characters. macOS fills in the rest (emoji, many other languages) with a standard font, which will look out of place but stay readable.

## Later ideas

| Idea | What it adds | Watch out for |
|---|---|---|
| **Ask about the clipboard** | A simpler version of the above | Clipboards can hold passwords; only on request |
| **Ask about the screen** | "What does this error mean?" | Needs Screen Recording permission; sends a picture of your screen |
| **Web search** | Current answers | Slower; uses more of the plan; means turning on one Claude Code tool |
| **Do things on the Mac** | Open apps, set reminders | Claude Code can do this, but must ask before each action |
| **History** | Find old answers | Stores conversations on disk |

Asking about the clipboard is the best first addition: useful, and no new permission.
