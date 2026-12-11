# Cmd-K Design System

A native Mac utility. It should feel like part of macOS, with one signature: **the ultramarine keycap**. It is the app icon, and it is how the trigger (⌘K) is drawn everywhere in the app. The tokens live in `Sources/CmdK/Theme.swift`; take values from there, never inline. `make lint-design` (run by `make test`) fails on a literal anywhere else, and `make snapshots` renders every pane in light and dark mode to check by eye.

## Principles

- **Native first.** System fonts, system controls, semantic colours, light and dark mode for free. Look like System Settings.
- **One signature.** The trigger is always an ultramarine sculpted keycap, like the icon: in the route card and the trigger recorder. Other keys in the route card are plain sculpted caps. Everywhere else, shortcuts are plain secondary text, like a real menu.
- **Colour means something.** Each colour is a state (see Colour). Never colour for decoration.
- **Clickable looks clickable.** Anything you can click is a system button, a field, or a shaded bar that lights up on hover. Plain text is never a control.
- **Plain words.** Say what happens ("Opens Command Palette", "Sends ⌘L"), not how it's built ("Layer 1: saved menu path").

## Layout

- **Settings window**: a sidebar (Apps, Patterns, General) and a detail area, like System Settings. Minimum 860 × 540; the user's size is kept.
  - Each pane is pinned to the window's size, so a long list scrolls instead of stretching the window.
  - The sidebar's bottom always shows the status as a button to General.
- **Every pane has the same frame**: the title in the toolbar, then a `PaneHeader` (one line on what the pane is for, with the pane's own control on the right), then the content, then a `PaneFooter` bar when there are actions or a count. Headers have 24pt sides and 16pt top and bottom; footers are 40pt tall.
  - **Apps**: header with the Open, Assigned, No Palette and All filter. Then a 300pt list (footer: app count) beside the selected app's detail: header, route card, menus.
  - **Patterns**: header with **Easy matching**. Then the list over the selected pattern's hits. Footer: **Add Pattern**, **Remove**, **Restore Defaults**.
  - **General**: header, then a grouped Form, one section per topic.
- **Alignment**: left-aligned text; numbers and shortcuts right-aligned.

## Type

System font (SF Pro) only. Sizes come from the Dynamic Type styles.

| Use | Style |
|---|---|
| App name in the detail header | `.title2`, semibold |
| Route target ("Command Palette") | `.title3`, medium |
| Section titles ("Menus") | `.headline` |
| Body, menu rows, explanations | `.callout` |
| Counts, subtitles, hints | `.caption`, secondary |
| Sidebar items | `Font.sidebarItem`: 14pt, medium |
| The Cmd-K name in the sidebar | `Font.brand`: SF Rounded 17pt, semibold |
| Group bar chevron | `Font.disclosure`: 10pt, semibold |
| Toast | `Font.toastTitle` (body, medium) over `Font.toastDetail` (subheadline) |
| Regex fields | body, monospaced |
| Keycaps | `Keycap.small` / `.large`: SF Rounded, 11pt medium / 15pt semibold |

Hierarchy comes from weight and colour (primary, secondary, tertiary), not from extra sizes.

## Brand

| Token | Hex | Use |
|---|---|---|
| `Brand.ultramarine` | `#5A67F6` | the trigger's keycap face (and the app icon); nowhere else |
| `Brand.light` | `#7B87FF` | top of the keycap face (lit from above) |
| `Brand.skirt` | `#2A34A8` | the keycap's side walls |
| `Brand.legend` | `#F5F6FF` | letters on a brand keycap |
| Graphite | `#3A3D44` → `#1C1E22` | the icon's tile only: a keyboard deck |

- **The icon** (`scripts/make-icon.swift`, built with `make icon` into `Resources/AppIcon.icns`): one ultramarine keycap on a graphite tile. Legend K centred on its ink (not its line box), with ⌘ as a top-left sublegend, as on a real key.
- **The sidebar** opens with the icon and "Cmd-K" in SF Rounded semibold. Apps' sidebar tile is `Tint.apps` (Apple blue).
- **No app tint.** Buttons, toggles, focus rings and list selection follow the Mac's accent colour, like any native app. Meanings use Apple's system colours, which adapt to dark mode and Increase Contrast.

## Colour

Apart from the brand, all colours are system colours, so they adapt to light and dark mode.

| Token | Colour | Means |
|---|---|---|
| `Tint.opens` | blue | ⌘K opens a palette; the item ⌘K runs |
| `Tint.sends` | teal | ⌘K sends a shortcut |
| `Tint.apps` | blue | the Apps sidebar tile |
| `Tint.patterns` | purple | the Patterns sidebar tile |
| `Tint.patternHit` | purple, 70% | a pattern matches this item (not the winner) |
| `Tint.attention` | orange | no palette, or something needs a look |
| `Tint.ok` | green | working, allowed |
| `Tint.error` | red | broken input (an invalid regex), a failed save |
| `Tint.off` | grey | paused, not known yet; the General sidebar tile |
| `Tint.onTint` | white | symbols and numbers on a coloured tile or badge |
| `Fill.subtle` | primary, 5% | bars, hover on rows |
| `Fill.hover` | primary, 9% | a bar under the pointer |
| `Fill.selected` | `Tint.opens`, 16% | the row ⌘K runs |
| `Fill.guide` | secondary, 25% | indent guide lines |
| `Fill.control` | quaternary, 60% | the search field, the status button |
| `Fill.card` | quaternary, 50% | the route card |
| `Fill.warning` | attention, 12% | the broken-file banner, an ambiguous app's bar |
| `Fill.keycapSkirt` | primary, 18% | a plain keycap's side walls |
| `Fade.dimmed` | 50% opacity | an app that isn't running; a chevron that can't fold |

Sidebar icons use the System Settings style: a white SF Symbol on a gradient tile (Apps `Tint.apps`, Patterns `Tint.patterns`, General `Tint.off`).

## Spacing, Radius, Height

- **Spacing** on a 4pt grid: `xxs` 2 (stacked lines of text only), `xs` 4, `s` 8, `m` 12, `l` 16, `xl` 24. Panes have 24pt margins.
- **Radius** (always continuous corners): `keycap` 4, `small` 6 (rows, large keycaps), `medium` 8 (bars, fields, tiles, the status button), `large` 12 (cards, the toast).
- **Stroke**: `hairline` 0.5 (field and keycap borders), `guide` 1 (indent guides).
- **Height**: menu rows 28pt, group bars 30pt, footers 40pt. Sidebar rows use the large sidebar size plus 4pt padding.
- **Icon**: `inline` 16 (in a bar), `list` 28 (app lists, sidebar tiles), `brand` 32 (sidebar mark), `sheet` 40, `header` 48; dots 8 (status) and 6 (folded winner); badges 16.
- **Indent**: menu rows hang under their bar. The chevron is 16pt wide; the guide line runs under its centre (`Indent.guide`), and a row's text starts where the bar's title does (`Indent.text`, 32).
- **Layout**: window minimum 860 × 540 (default 960 × 620), sidebar 180–240, app list 300, menus search 220, sheet 600 × 560, shortcut column 44; the toast sits 18% up the screen (`toastRise`).

## Components

| Component | Where | Notes |
|---|---|---|
| `Keycap`, `ShortcutKeys` | route card, recorder | One sculpted cap per key (⇧ ⌘ P): a darker skirt with the face raised 2–3pt. `.brand` for the trigger, `.plain` for other keys |
| `AppIconView` | lists, headers, sheet | The app's real icon; 28pt in lists, 52pt in the header, 40pt in the sheet |
| Route card | app detail | Trigger keycaps → what runs (title, its menu, its shortcut), then where the rule comes from |
| Group bar | app menus, pattern hits | A top-level menu: chevron, title, count; click to fold, and a small `Tint.opens` dot when the item ⌘K runs is folded inside. In pattern hits, an app: icon, name, count (doesn't fold); `Fill.warning` when the pattern is ambiguous there |
| `MenuPathRow` | app menus, pattern hits | The full path (`Edit › Writing Tools › Proofread`), parents dimmed, guide line, shortcut right-aligned. In Apps, hover shows **Use for ⌘K** |
| `RunsBadge` | menu rows | "✓ ⌘K runs this" in `Tint.opens`, on a `Fill.selected` row: the item the trigger runs, in Apps and in Patterns alike |
| Hit badge | path rows | Pattern number in a circle: `Tint.opens` for the winner, `Tint.patternHit` otherwise |
| `SearchField` | app list, app menus, pairing sheet | Magnifying glass, rounded field, clear button. No pane puts controls in the toolbar, so every title sits in the same place |
| `PaneHeader` | top of every pane | Secondary text on what the pane is for; the pane's own control on the right |
| `PaneFooter` | bottom of a pane or list | Divider, then actions left and a count or reset right, 40pt |
| `StatusDot` | status button, folded group bar | A dot in a state's colour. `CmdKStatus.tint` (green on, grey paused, orange on trouble) also colours General's status symbol |
| Status button | sidebar bottom | `StatusDot` + message + chevron, on `Fill.control` |
| Check row | Inspector | A live check: ✓ in `Tint.ok`, ✗ in `Tint.attention`, ? in secondary for "Can't tell"; the detail right-aligned |
| Lock button | Inspector header | **Lock in 3 s** → "Locking in 2…" → **Unlock**, with a "Locked" label in `Tint.attention` while frozen |
| Toast | screen, lower third | Material panel, `large` radius, about 0.9s, never takes focus |

## Copy

- Sentence case for text, title case for buttons and menu items (Mac convention): **Use for ⌘K**, **Restore Defaults**.
- Say what happens, from the user's side: "Opens Command Palette", "Uses its own ⌘K", "No palette found".
- Buttons name their action, and the result uses the same word: **Use for ⌘K** → "⌘K runs this".
- Empty states say why and what to do: "Every app has a palette", "Pick an app and choose Change… to give it a rule".
- Errors say what's wrong and the fix, without apologising.
- Always show the real trigger (`config.trigger.display`), never a hard-coded "⌘K".

## Menu Bar

- Icon: ⌘ when on, greyed when paused, a lock under Secure Input, a warning triangle for permission or listener problems.
- Menu order: status line (with its fix), the front app (name, what ⌘K does, **Set ⌘K for…**, **Show Menus**), **Pause**, **Settings…**, **Quit**. Each action has an SF Symbol.

## Checklist for New UI

- Values come from `Theme`; no new literal radii, colours, sizes or fonts. `make lint-design` passes.
- Lists are plain (no striped rows); search boxes are `SearchField`.
- Run `make snapshots` and look at light and dark, default and minimum window size.
- Every control is a system control or a hover-lit bar.
- Colour only for the states above.
- Keycaps only for the trigger and the route; ultramarine only for the trigger's keycaps; meanings in Apple's system colours.
- Check light and dark mode, and a long list in a small window.
