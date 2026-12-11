# Supported Apps

What ⌘K does in each app, as built in. Checked against the real menus of the apps installed on a test Mac on 2026-12-03. Your own rules override any of these.

## Opens the App's Palette

| App | How | Opens |
|---|---|---|
| Visual Studio Code | menu item `View › Command Palette…` | Command Palette (⇧⌘P) |
| Zed | menu item `Go › Command Palette...` | Command Palette (⇧⌘P) |
| CodeEdit | menu item `View › Show Command Palette` | Command Palette (⇧⌘P) |
| Ghostty | menu item `View › Command Palette` | Command Palette (⇧⌘P) |
| cmux | menu item `File › Command Palette…` | Command Palette (⇧⌘P) |
| Claude | menu item `View › Command Palette…` | Command Palette (⌘K) |
| Figma | menu item `Figma › Actions…` | Actions |
| Beeper | menu item `Beeper › Command Bar…` | Command Bar (⌘J) |
| Obsidian | shortcut ⌘P | Command palette |
| Xcode | shortcut ⇧⌘O | Open Quickly |
| Microsoft Teams | shortcut ⌘E | Search box (Teams has no palette) |
| Safari, Chrome, Arc, Firefox, Edge, Brave, Helium, Ardia | shortcut ⌘L | Address bar (Command Bar in Arc and Ardia) |
| Cursor, Sublime Text | shortcut ⇧⌘P | Command Palette |
| JetBrains IDEs, Android Studio | shortcut ⇧⌘A | Find Action |

Cursor, Sublime Text, JetBrains and Android Studio weren't installed on the test Mac, so those are unchecked.

## Passes ⌘K Through

The app's own ⌘K is already its palette.

| App | ⌘K there |
|---|---|
| Slack | Switch to Channel |
| Superhuman | Command palette |
| Akiflow | Command bar |
| Discord | Quick Switcher |
| Linear | Command menu |
| Raycast | Action panel |

Browsers used to pass ⌘K through to websites. They now get ⌘L instead. To give a site its own ⌘K back, set that browser to **Pass ⌘K through**.

## Found by Patterns

Any app with a menu item like "Command Palette" or "Command Bar" works with no rule. For example, Godot's editor lists `Command Palette...` once a project is open.

## No Palette Found

⌘K does what it always did there, and the notice shows. Checked on the test Mac:

- Finder (Connect to Server), Terminal and kitty (clear)
- Microsoft Word, Excel, PowerPoint (Insert Hyperlink)
- Zoom, Spotify, IINA, OpenCode, Floe

Set a rule from the menu bar icon if you want something else, or **Pass ⌘K through** to hide the notice.
