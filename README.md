# CmdK

One key opens the command palette in whatever Mac app is in front.

- Press **⌘K** in VS Code, and you get VS Code's Command Palette (normally ⇧⌘P).
- Press **⌘K** in Ghostty, and you get Ghostty's palette.
- Press **⌘K** in Slack, and Slack's own ⌘K switcher opens, as before.
- In an app with no palette, ⌘K does what it always did. A small notice says so.

CmdK has **no palette of its own**. It only opens the one the app already has.

It's a small menu bar app (no Dock icon) for macOS 14 or later.

## Install

### Download

Apple silicon Macs only (M1 or later).

1. Get **CmdK-x.y.z.zip** from [Releases](https://github.com/MintCollector/cmd-k/releases/latest), unzip it, and move **CmdK.app** to Applications.
2. Open it. macOS blocks it the first time, because it isn't notarized by Apple. Go to **System Settings › Privacy & Security** and click **Open Anyway**.
3. Turn on **CmdK** in **System Settings › Privacy & Security › Accessibility**.

To update: replace the app, then remove CmdK from the Accessibility list with **−** and add it again. Each release has a new signature, so macOS forgets the old permission.

### Build From Source

Keeps the Accessibility permission across updates. On the Mac that will run it:

```sh
git clone https://github.com/MintCollector/cmd-k.git ~/code/cmd-k
cd ~/code/cmd-k
make cert      # once per Mac: creates the "CmdK Local Signing" certificate
make install   # builds, signs, installs to ~/Applications and launches
```

Then turn on **CmdK** in **System Settings › Privacy & Security › Accessibility**.

To update later: `make update` (pulls, then installs).

## How ⌘K Is Decided

For the app in front, CmdK goes down these layers and stops at the first that applies:

1. **Saved pairing.** A menu item (such as `View › Command Palette…`) or a shortcut (such as ⇧⌘P), built in or set by you.
2. **Pass through.** The app's palette is already ⌘K (Slack, Superhuman, Discord). The key goes to the app untouched.
3. **Patterns.** An ordered list of regexes, matched against every menu item title. The first pattern that matches wins, so `command\s*palette` beats `all\s+commands`.
4. **Nothing found.** ⌘K goes to the app as usual, and a small notice says so.

Whatever the layer, if another app's panel has the keyboard (Floe, Raycast), the app has no window open, or its palette item is greyed out, ⌘K goes on as usual.

Details: [docs/guide.md](docs/guide.md).

## Using It

- **Menu bar icon (⌘)**:
  - Shows whether ⌘K is working, and what it does in the app in front.
  - **Set ⌘K for _app_…**: pick a menu item, record a shortcut, or pass ⌘K through, for the app in front.
  - **Pause ⌘K**, **Settings…** (Apps, Patterns and General).
- **Opening CmdK again** (Finder, Spotlight, Raycast) while it runs shows Settings.
- **Browsers**: ⌘K focuses the address bar (⌘L).
- **Settings › Apps**: every app and what ⌘K does there, with its full menus. Start here when an app doesn't do what you expect.
- **Menu files**: each app's menus are saved as text in `~/Library/Application Support/CmdK/menus/`. Handy for writing new rules.

## Docs

- [User guide](docs/guide.md): the layers, settings, the config file, adding an app, troubleshooting.
- [Supported apps](docs/apps.md): what ⌘K does in each known app.
- [Development](docs/development.md): building, signing, project layout, tests.
- [Design system](docs/design.md): layout, type, colour, components and copy rules for the UI.
