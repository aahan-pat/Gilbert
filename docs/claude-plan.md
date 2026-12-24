# Claude in Gilbert: build plan

See also [the experience](claude-experience.md) and [how it works](claude-technical.md).

## Decisions

| Question | Decision |
|---|---|
| How does Gilbert reach Claude? | Through Claude Code on this Mac, using the existing Pro sign-in (**decided**) |
| Language | Swift, like the rest of Gilbert |
| Model | Sonnet at low effort to start |
| What can it do? | Answer only: no files, commands or connected services |
| Where does the answer go? | Below the question, in the same area |
| Does it follow the cursor? | Yes, the whole time (**decided**) |
| Remember conversations? | In memory only, until about 10 minutes of quiet |

Everything not marked decided is a suggestion that can still change.

## Steps

Each step works on its own and can be tried before starting the next.

1. **Answers on screen, no Claude yet (built).** Add the `Assistant` interface and `FakeAssistant`. Keep the textbox open after Return, and show a canned answer appearing word by word. Escape stops, then closes.
   *Done when* a long fake answer can be read, scrolled, copied and stopped.
2. **Talk to Claude Code.** Add `ClaudeCode`, tested against saved output. Print to Terminal first.
   *Done when* a real question gets a real answer in Terminal, and quitting Gilbert leaves no process behind.
3. **Connect them.** Replace the canned answer, add the thinking state and readable error messages.
   *Done when* turning off Wi-Fi gives a clear message instead of silence.
4. **Follow-ups.** Keep the conversation open, and add "New conversation" to the menu.
   *Done when* "make that shorter" works.
5. **Personality.** Tune the instructions and add cat poses.
6. **More context.** Start with the clipboard, then selected text.

Step 1 comes first because the feel of reading an answer is the biggest unknown, and it uses none of the plan's allowance.

## Open questions

- Is Gilbert mainly for quick questions, or should it eventually do things on your Mac?
- How much personality should Gilbert have?
