# Development

## Build Commands

Run on the Mac that will run Cmd-K. The signing certificate lives in that Mac's login keychain.

| Command | Does |
|---|---|
| `make cert` | Creates the "CmdK Local Signing" certificate. Once per Mac. May ask for your login password. |
| `make install` | Builds, signs, installs to `~/Applications/Cmd-K.app`, relaunches. |
| `make update` | `git pull --ff-only`, then `make install`. |
| `make test` | Runs the design lint, then the unit tests (`swift test`). |
| `make lint-design` | Flags UI values that should come from `Theme` (see [design system](design.md)). |
| `make snapshots` | Renders every Settings pane, the sheet, hits and the toast, light and dark, to `build/snapshots/`. Sample menus, offscreen, debug build; never touches your settings. |
| `make dump` | Prints what ⌘K does in every open app. `ARGS=--tree` adds full menus. |
| `make app` | Builds `build/Cmd-K.app` without signing. |
| `make release` | Tests, builds an Apple silicon (arm64) `Cmd-K.app`, signs it with the release certificate, zips it, tags `v<version>` and publishes a GitHub release. `DRY_RUN=1` stops after the zip. |
| `make clean` | Removes `build/` and `.build/`. |

## Why the Signing Certificate

- macOS ties the Accessibility permission to the app's signature.
- An ad hoc signature changes on every build, so the permission is lost each time.
- A stable self-signed certificate keeps it across rebuilds.
- `make install` stops with an error if the certificate is missing, rather than signing another way.

## Releasing

0. Once, on the Mac that publishes: `make release-cert`. It makes the "CmdK Release Signing" certificate in its own keychain, `~/Library/Keychains/cmdk-release.keychain-db`, with a random password saved in the login keychain (`cmdk-release-keychain`).
1. Bump `CFBundleShortVersionString` in `Resources/Info.plist`, commit, and push to `main`.
2. `make release`. It refuses a dirty tree, a branch other than `main`, a `main` that differs from `origin/main`, or a tag that already exists.

- `CFBundleVersion` in the release is the commit count, so each build number is higher than the last.
- Users' Accessibility permission is keyed to the release certificate, so it carries over between releases. **Every release must use the same certificate.** A new one makes every user grant Accessibility again. Keep a backup of the keychain file and its password.
- The certificate is self-signed, not Apple's, so users still click **Open Anyway** once.

## Requirements

- macOS 14 or later.
- Swift 6 toolchain (Xcode or Command Line Tools). The package uses the Swift 5 language mode.

## Project Layout

| Target | What |
|---|---|
| `CmdKCore` | Pure logic, no system calls. Config, layers, patterns, cache, key handling. All the tests are here. |
| `CmdKSystem` | Accessibility menu reading, sending keys and clicks, the keyboard event tap. |
| `CmdK` | The menu bar app: AppKit and SwiftUI settings window, notice. UI tokens in `Theme.swift` ([design system](design.md)). |
| `cmdk-dump` | Command-line debug tool. Prints what ⌘K does in each open app. |

Key files in `Sources/CmdKCore`:

- `Defaults.swift`: built-in app rules and default patterns. Add new apps here.
- `Resolver.swift`: the four layers.
- `PatternMatcher.swift`: pattern matching and tie-breaks.
- `MenuCache.swift`: per-app cache, staleness, text files.
- `KeyHandler.swift`: what the event tap calls. Decides from a snapshot only.
- `ConfigStore.swift`: reading, merging and saving `config.json`.

## Rules the Code Keeps

- **The tap never waits.** The event tap callback decides from cached data only. No Accessibility or AppKit calls on the tap thread, so a frozen app can't stall typing.
- **Only the trigger key is touched.** Every other key passes straight through.
- **Our own keys are marked.** Keys Cmd-K sends carry a user-data marker (`0x434D444B`, "CMDK") and the tap ignores them.
- **Accessibility calls time out after 1s**, and run on a serial queue that drops jobs older than 1s.
- **A menu read with fewer than 2 menus is rejected** (an app still starting or quitting).
- **UI values come from `Theme`.** `make lint-design` fails on a raw colour or a literal size, spacing, radius, font size or opacity in `Sources/CmdK`. A line that truly needs one ends with `// design-ok: <reason>`; the reason is required. Strings and trailing comments are ignored. New rule? Add a line to `scripts/check-design-fixture/Bad.swift`.

## Adding a Built-in App

1. Open the app, then `make dump ARGS=--tree`, or read its file in `~/Library/Application Support/CmdK/menus/`.
2. If its palette is in a menu, add a `.menuPath`. If not, a `.shortcut`. If ⌘K already is the palette, add it to the pass-through list.
3. Add the expectation to `Tests/CmdKCoreTests/DefaultsTests.swift`.
4. `make test`, then `make install`.
