# Cmd-K User Guide

## The Idea

- Every Mac app puts its palette on a different key: VS Code ⇧⌘P, JetBrains ⇧⌘A, Obsidian ⌘P, Slack ⌘K.
- Cmd-K makes one key (⌘K by default) open whichever palette the front app has.
- It never adds a palette of its own. An app with no palette keeps its normal ⌘K.

## The Layers

When you press the trigger key, Cmd-K looks at the front app and goes down these layers. The first one that applies decides.

### 1. Saved Pairing

A per-app rule, built in or yours. One of:

- **Menu item**, such as `View › Command Palette…`.
  - If the item has its own shortcut, Cmd-K sends that shortcut. So if you rebind the palette inside the app, Cmd-K follows.
  - If it has none, Cmd-K clicks the item.
  - If the item has gone (the app changed its menus), Cmd-K falls back to the patterns, and the Apps section says your saved item is missing.
- **Shortcut**, such as ⇧⌘P. Cmd-K sends it to the app. For palettes that aren't in any menu.
- **Pass through**: see layer 2.

Your rules always win over built-in ones.

### 2. Pass Through

- For apps whose palette is already ⌘K and isn't in any menu: Slack, Superhuman, Akiflow, Discord, Linear, Raycast.
- Browsers don't pass through: ⌘K sends ⌘L (the address bar, or Arc's and Ardia's Command Bar). Set a browser to pass through if you'd rather websites got their own ⌘K.
- The key goes to the app untouched. If you change the trigger key, Cmd-K sends ⌘K to these apps instead.

### 3. Patterns

- An ordered list of regular expressions, matched against **menu item titles**.
- **Easy matching** (on by default): case is ignored, and a pattern can match anywhere in a title. Turn it off for plain regex: case matters, and `^` or `$` pin a pattern to the start or end of the title (`^Com`, `^.om`). Add `(?i)` to one pattern to ignore case again. The built-in patterns are lowercase, so with Easy matching off they stop hitting: the hits panel shows it at once.
- Patterns are checked in order. The **first one that hits exactly one item** in the app wins, wherever that item sits in the menus.
- A pattern that hits **several items** in an app is ambiguous there: it picks nothing, and the next pattern is tried. Greyed-out items count.
- A trailing `…` or `...` is ignored when matching.
- Defaults, in order:

  | # | Pattern | Example match |
  |---|---|---|
  | 1 | `command\s*palette` | Ghostty: View › Command Palette |
  | 2 | `command\s*bar` | Beeper: Beeper › Command Bar… |
  | 3 | `show\s+all\s+commands` | VS Code: Help › Show All Commands |
  | 4 | `all\s+commands` | |
  | 5 | `open\s+quickly` | Xcode: File › Open Quickly… |
  | 6 | `find\s+action` | JetBrains: Help › Find Action… |
  | 7 | `go\s+to\s+anything` | |
  | 8 | `quick\s+open` | |

- A pattern find is used automatically. It becomes your rule only if you choose **Keep This Item** in the Apps section.

### 4. Nothing Found

- ⌘K goes to the app as usual. Terminal still clears; Finder still opens Connect to Server.
- A small notice appears in the lower third of the screen: "No ⌘K palette for Terminal".
- It also appears when Cmd-K hasn't read the app's menus yet (an app that just opened).
- It never appears for apps set to pass through.
- Turn it off in **Settings › General**. To silence it for one app, set that app to **Pass ⌘K through**.

### Whatever the Layer: Cmd-K Checks First

Just before it acts, Cmd-K checks three things. If any fails, ⌘K goes on to the app as if Cmd-K weren't there:

- **Another app has the keyboard.** A launcher such as Floe, Raycast, Spotlight or Alfred is open over the app, so ⌘K reaches the launcher.
- **The app has no window open.**
- **Its palette menu item is greyed out or gone.**

A keyboard or window check that can't get an answer (the app is busy) counts as passed. A palette item that can't be read counts as gone, so ⌘K goes on to the app. Cmd-K stops at the first check that fails, so a busy app never holds up a launcher's ⌘K.

## Menus and the Cache

- Cmd-K reads an app's menus in the background when the app comes to the front.
- The result is cached per app, so pressing ⌘K never waits on a slow app.
- **Until Cmd-K finds a palette**, it reads the app's menus every time the app comes to the front, and once more 2 seconds later if that read misses it (VS Code builds its menus just after it comes to the front).
- **Once found, the palette is locked in**, even across app updates. Only **Read Menus Again** (Settings › Apps) or a change to your patterns replaces it. If the item is gone when you press ⌘K, the key goes on to the app.
- Each app's menus are also saved as text in `~/Library/Application Support/CmdK/menus/`, for example `Slack [com.tinyspeck.slackmacgap].txt`:
  - Every item with its shortcut.
  - `(disabled)` for greyed-out items.
  - `[#n]` where pattern n matches.
  - `★` on the item ⌘K will use.

## Menu Bar Menu

Click the ⌘ icon in the menu bar.

- **Status line**: "⌘K is on", or what's wrong, with the fix when there is one (**Open Accessibility Settings…**, **Try Again**).
- **The app in front**, by name, then:
  - what ⌘K does there, such as "⌘K opens View › Command Palette",
  - **Set ⌘K for _app_…**,
  - **Show _app_'s Menus**: its text file from the menus folder.
  - When Cmd-K's own Settings window is in front, this is the app you were in before.
- **Pause ⌘K / Resume ⌘K**: lets ⌘K through everywhere until you resume. Kept across restarts.
- **Settings…** and **Quit Cmd-K**.

The icon:

| Icon | Means |
|---|---|
| ⌘ | On |
| ⌘, greyed | Paused |
| 🔒 | Blocked by Secure Input (see Troubleshooting) |
| ⚠️ | Needs Accessibility permission, or the key listener is off |

## Settings Window

Open it from the menu bar icon › **Settings…**, or by opening Cmd-K again while it runs (Finder, Spotlight, Raycast).

A sidebar with four sections. The bottom of the sidebar always shows whether ⌘K is working.

- **Apps**: every app and what ⌘K does there.
  - **Open** lists running apps; **All** adds every app Cmd-K has read and every app with a rule.
  - Each row shows the app's icon and what ⌘K does, such as "Opens Command Palette" or "Sends ⌘L". An orange mark means no palette was found.
  - Pick an app to see:
    - the route, drawn as keys: ⌘K → the menu item or shortcut it runs,
    - where that comes from: a built-in rule, your rule, or a pattern (with its number),
    - the app's full menus, with pattern hits numbered and the item ⌘K runs highlighted. **Filter** searches them.
  - Buttons: **Change…** (pick a menu item, record a shortcut, or use the app's own ⌘K) and **Test** (brings the app forward and presses ⌘K).
  - The **…** menu: **Keep This Item** (turns a pattern find into your rule), **Use Its Own ⌘K**, **Back to Built-in Rule** or **Remove My Rule**, **Read Menus Again**, **Open Menus File**.
- **Patterns**: the layer 3 list. Drag to reorder, switch each on or off, **+** and **−** to add or remove. **Restore Defaults** brings the built-in list back.
- **Inspector**: what Cmd-K sees right now, live while the pane is open. Leave Settings beside another app and switch to it: the screen follows.
  - **⌘K would**: what pressing ⌘K now would do, and each live check: does the app have the keyboard, does it have a window, is its palette item enabled.
  - **App in front** and **Keyboard**: the app Cmd-K acts for, and the app that actually has the keyboard. A warning mark means they differ, such as a launcher open over the app.
  - **Last ⌘K**: what the last press did and how long the checks took.
  - **Menus**: the app's menus read live (every 2 seconds), greyed items dimmed, the item ⌘K runs marked.
  - **Lock in 3 s**: counts down, then freezes the screen. Open a launcher or switch apps during the countdown, then come back and read it. **Unlock** goes back to live.
  - Each row shows its hits and how many apps it picks the palette in. An orange ⚠ means it hits several items in some app.
  - Select a row, or type in it, and the panel below lists **every menu item it hits**, across every app whose menus have been read. It updates as you type.
  - Each hit is marked: **Picks the palette**, **Beaten by #n** (an earlier pattern wins there), **App has its own rule**, or, in orange, **N hits: picks nothing**.
  - A new, empty pattern lists every menu item, so you can see what titles exist before you write it.
  - Invalid regexes show in red, with the reason in the panel.
  - **Easy matching** is the switch at the top.
- **General**: status and pause, trigger key, the no-palette notice, open at login, Accessibility, and buttons to show the settings file and the menus folder.

## Adding an App

Fastest way, with the app in front:

1. Menu bar icon › **Set ⌘K for _app_…**
2. Pick one:
   - a **menu item** from the searchable list (best: follows rebinding),
   - **Record shortcut** (for palettes that aren't in a menu),
   - **Pass ⌘K through** (the app's own ⌘K is what you want).

To find the right item, open the app's file in the menus folder and search it.

If many apps share a naming style, add a **pattern** instead, so they all work at once.

## The Config File

`~/Library/Application Support/CmdK/config.json`. It holds only your changes; built-ins live in the app.

```json
{
  "trigger": { "keyCode": 40, "modifiers": ["command"] },
  "entries": {
    "com.apple.TextEdit": { "menuPath": ["Format", "Font", "Show Fonts"] },
    "com.example.editor": { "shortcut": { "keyCode": 35, "modifiers": ["shift", "command"] } },
    "com.apple.Terminal": "passThrough"
  },
  "patterns": [
    { "regex": "command\\s*palette" },
    { "regex": "command\\s*bar", "enabled": false }
  ],
  "showFallThroughToast": true
}
```

- Every key is optional.
- `keyCode` is the Mac virtual key code (40 is K, 35 is P). Modifiers: `command`, `shift`, `option`, `control`.
- `patterns`, if present, **replaces** the default list entirely, so the order is exactly yours. Leave it out to get the defaults (and any new ones in later versions).
- Hand edits take effect when Cmd-K restarts (`make install` or Quit and reopen). If the file can't be read, Cmd-K keeps working with built-ins and shows a red banner in Settings, with an option to replace the broken file (a backup is kept as `config.json.broken-<date>`).

## Files

| File | What |
|---|---|
| `~/Library/Application Support/CmdK/config.json` | Your settings |
| `~/Library/Application Support/CmdK/menu-cache.json` | Cached menus and pattern results |
| `~/Library/Application Support/CmdK/menus/*.txt` | Readable menus, one file per app |
| `~/Applications/Cmd-K.app` | The app |

## Troubleshooting

- **⌘K does nothing new anywhere.**
  - Check **System Settings › Privacy & Security › Accessibility**: Cmd-K must be on.
  - Settings › General shows the permission status.
- **Accessibility was on, but stopped working after an update.**
  - The build wasn't signed with "CmdK Local Signing". Install with `make install`, which refuses to sign any other way.
  - If it still fails, remove Cmd-K from the Accessibility list, add it again.
- **The wrong thing opens in one app.**
  - Open Settings › Apps and pick the app. It shows what ⌘K runs and why.
  - Fix it with **Set pairing…**, or reorder or disable a pattern.
- **⌘K over a launcher (Floe, Raycast) opened the app's palette instead.**
  - Cmd-K now checks who has the keyboard first, so the launcher gets ⌘K. Settings › Inspector shows who has it.
- **⌘K passes through the first time in a new app.**
  - The menus weren't read yet. The notice says "hasn't read … menus yet". The next press works.
- **A saved menu item stopped working after an app update.**
  - Cmd-K ignores an added or dropped "…" and letter case. After any other title change ⌘K goes on to the app. Cmd-K doesn't re-read menus after an update, so press **Read Menus Again** in Settings › Apps; it then shows "your saved item is missing" if the item moved. Set it again.
- **The icon is a lock and ⌘K does nothing new.**
  - Some app has Secure Input on, so macOS hides every key from Cmd-K. The menu names the app when macOS says which.
  - Usually a password field, or a terminal's **Secure Keyboard Entry** (Ghostty and Terminal have it in their app menu). Turn that off, or leave the password field.
- **The icon is a warning triangle.**
  - Open the menu: it says which problem and offers the fix.
- **See what Cmd-K sees from the terminal:** `make dump` (add `ARGS=--tree` for full menus).
