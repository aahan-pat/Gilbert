# Claude in Gilbert: build plan

See also [the experience](claude-experience.md) and [how it works](claude-technical.md).

## Decisions

| Question | Decision |
|---|---|
| How does Gilbert reach Claude? | Through Claude Code on this Mac, using the existing Pro sign-in (**decided**) |
| Language | Swift, like the rest of Gilbert |
| Model | Sonnet at low effort to start |
| What can it do? | Answer only: no files, commands or connected services |
| What does it see? | Your question and any text you've highlighted, included automatically (**decided**) |
| Where does the answer go? | Below the question, in the same area |
| Does it follow the cursor? | Yes, the whole time (**decided**) |
| How much personality? | Light: warm, brief and a little dry, with only the odd cat remark |
| Remember conversations? | Until the conversation is closed or Gilbert quits (**decided**) |

Everything not marked decided is a suggestion that can still change.

## Steps

Each step works on its own and can be tried before starting the next.

1. **Answers on screen (built).** Add the `Assistant` interface. Keep the textbox open after Return, and show the answer appearing word by word. Escape stops, then closes.
   *Done when* a long answer can be read, scrolled, copied and stopped.
2. **Talk to Claude Code (built).** Add `ClaudeCode`, tested against saved output. Print to Terminal first.
   *Done when* a real question gets a real answer in Terminal, and quitting Gilbert leaves no process behind.
3. **Connect them (built).** Show Claude's answers in the textbox, with a thinking state and one default message when Claude isn't working.
   *Done when* turning off Wi-Fi shows that message instead of silence.
4. **Follow-ups (built).** Keep the conversation open, and start a new one when `/new` is typed.
   *Done when* "make that shorter" works.
5. **Personality (instructions built).** Tune the instructions. Cat poses come later, with custom art.
6. **More context (highlighted text built).** Send the text highlighted in the app in use along with the question. The clipboard could come later.
   *Done when* highlighting a paragraph and asking "explain this" works in the apps you use.

## Open questions

- Is Gilbert mainly for quick questions, or should it eventually do things on your Mac?
