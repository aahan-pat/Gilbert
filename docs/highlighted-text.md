# Highlighted text isn't working

When it works, the text you highlighted appears above the line you type on as soon as you open Gilbert. If it doesn't, go through these steps in order.

## 1. Find out which app needs permission

If you installed Gilbert as an app, it's **Gilbert** itself.

With `swift run`, macOS gives the permission to **the app you start Gilbert from**, not to Gilbert. If you type `swift run Gilbert` in Terminal, that's Terminal. If you use another terminal app, or the terminal inside VS Code, it's that app.

If the permission is missing, the menu bar icon turns into a warning triangle, and its menu names the right app:

```
To use highlighted text, add Gilbert to ...
```

Choosing that message opens Privacy & Security in System Settings.

## 2. Give it permission

To see your macOS version, choose Apple menu > About This Mac.

### macOS 27.3 or later

1. Open **System Settings > Privacy & Security > System & App Protection Override**.
2. Click **+** and add the app from step 1.
3. Select **Choose Apps**, then pick the apps you want to highlight text in, such as Chrome and Notes.
4. When asked how long to allow it, choose the option that always allows it. Otherwise it stops working later.

Leave **Override System Protections** off. Gilbert doesn't need it.

The app won't be listed under **Accessibility**. From 27.3, that page is only for certain tools.

### Earlier versions

1. Open **System Settings > Privacy & Security > Accessibility**.
2. Turn on the app from step 1. If it isn't listed, click **+** and add it.

This lets it read from every app, because these versions can't limit it to some.

### What you're allowing

The app can read and control the apps you allowed. If it's a terminal app, so can anything else you run there. Gilbert only reads highlighted text, and only when you open it. No other permission is needed, such as Screen Recording or Full Disk Access.

## 3. Restart

Quit Gilbert by typing `/exit` in the chat, then start it again. If you use `swift run` and that isn't enough, quit and reopen the terminal app too.

## 4. Check the app you're highlighting in

| App | What to do |
|---|---|
| Chrome | Nothing extra |
| Notes | Nothing extra |
| VS Code | Open its settings with `Cmd + ,`, search for `accessibility support` and set **Editor: Accessibility Support** to **on**. This is its screen reader mode, so the editor may behave a little differently. |
| Terminals | Some, such as Rio, don't share highlighted text, and no permission changes that |

Other apps vary. To check your permission, try Notes first: if it works there, the permission is fine and the other app is the problem. On macOS 27.3 or later, make sure Notes is one of the apps you picked.

## What Gilbert's messages mean

| Message | Meaning |
|---|---|
| `To use highlighted text, add ...` | Permission is missing. Go to step 2. |
| `Can't see highlighted text in ...` | Permission doesn't cover this app. On macOS 27.3 or later, add it under **Choose Apps**. |
| `No highlighted text found in ...` | Nothing was highlighted, or the app doesn't share it. Go to step 4. |

The first is in the menu bar menu, the second in the chat, and the last only in the terminal.

## Still nothing?

- In `/settings`, under **Chat**, check that **Use highlighted text** is on.
- Highlight the text before you open Gilbert, and keep it highlighted.
- Text you've just sent isn't attached again in the same conversation, because Claude already has it. Type `/new` to start over.
- Password fields are always skipped.

## Turning it off

Turn off **Use highlighted text** in `/settings`, then remove the app from the page in step 2. Everything else in Gilbert works without the permission.
