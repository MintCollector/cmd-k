import SwiftUI

/// CmdK's design tokens. Every view takes its colours, spacing, sizes, radii, fonts and fades from
/// here; `make lint-design` flags a literal anywhere else. See docs/design.md.
enum Theme {
    /// The brand: the ultramarine keycap from the app icon. Only on the trigger's keycaps (and the
    /// icon). Everything else uses Apple's adaptive colours, and controls follow the Mac's accent.
    enum Brand {
        static let ultramarine = Color(red: 0x5A / 255, green: 0x67 / 255, blue: 0xF6 / 255)
        static let light = Color(red: 0x7B / 255, green: 0x87 / 255, blue: 0xFF / 255)
        static let skirt = Color(red: 0x2A / 255, green: 0x34 / 255, blue: 0xA8 / 255)
        static let legend = Color(red: 0xF5 / 255, green: 0xF6 / 255, blue: 0xFF / 255)
        /// The thin highlight round a brand keycap's face.
        static let rim = Color.white.opacity(0.25)
    }

    /// Meaning, never decoration. One colour per state.
    enum Tint {
        /// ⌘K opens a palette (a menu item, or found by a pattern). Also "the item ⌘K runs".
        static let opens = Color.blue
        /// ⌘K sends a shortcut.
        static let sends = Color.teal
        /// The Apps sidebar tile.
        static let apps = Color.blue
        /// Patterns: the sidebar tile, and the base of a pattern hit.
        static let patterns = Color.purple
        /// The Inspector sidebar tile.
        static let inspector = Color.indigo
        /// A pattern hit that isn't the winner.
        static let patternHit = patterns.opacity(0.7)
        /// No palette, or something needs attention.
        static let attention = Color.orange
        /// Working, allowed.
        static let ok = Color.green
        /// Broken input (an invalid regex) or a failed save.
        static let error = Color.red
        /// Paused, or not known yet. Also the General sidebar tile.
        static let off = Color.gray
        /// Symbols and numbers on a coloured tile or badge.
        static let onTint = Color.white
    }

    /// Fills that work in light and dark mode.
    enum Fill {
        /// Bars; hover on rows.
        static let subtle = Color.primary.opacity(0.05)
        /// A bar under the pointer.
        static let hover = Color.primary.opacity(0.09)
        /// The row ⌘K runs.
        static let selected = Tint.opens.opacity(0.16)
        /// Indent guide lines.
        static let guide = Color.secondary.opacity(0.25)
        /// Things you type in or click: the search field, the status button.
        static let control = AnyShapeStyle(.quaternary.opacity(0.6))
        /// A card that groups a result: the route card.
        static let card = AnyShapeStyle(.quaternary.opacity(0.5))
        /// Behind something that needs a look: the broken-file banner, an ambiguous app.
        static let warning = Tint.attention.opacity(0.12)
        /// The side walls of a plain keycap.
        static let keycapSkirt = Color.primary.opacity(0.18)
    }

    /// How much to fade something that is there but not live: an app that isn't running, a
    /// chevron that can't fold while searching.
    enum Fade {
        static let dimmed: Double = 0.5
    }

    /// Spacing on a 4pt grid. `xxs` is only for stacked lines of text.
    enum Space {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    /// Continuous-corner radii, by the size of the thing.
    enum Radius {
        /// Small keycaps.
        static let keycap: CGFloat = 4
        /// Rows, large keycaps, small badges.
        static let small: CGFloat = 6
        /// Bars, fields, sidebar icons, the status button.
        static let medium: CGFloat = 8
        /// Cards and the toast.
        static let large: CGFloat = 12

        static func shape(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }
    }

    /// Line widths.
    enum Stroke {
        /// Borders on fields and keycaps.
        static let hairline: CGFloat = 0.5
        /// The indent guide under a group's chevron.
        static let guide: CGFloat = 1
    }

    enum Height {
        /// A menu item row.
        static let row: CGFloat = 28
        /// A group bar (a top-level menu).
        static let bar: CGFloat = 30
        /// A pane's bottom bar.
        static let footer: CGFloat = 40
    }

    /// Square sizes for icons, tiles and dots.
    enum Icon {
        /// An app icon inside a bar (Patterns hits).
        static let inline: CGFloat = 16
        /// An app icon in a list; a sidebar tile.
        static let list: CGFloat = 28
        /// The CmdK icon at the top of the sidebar.
        static let brand: CGFloat = 32
        /// An app icon in the pairing sheet.
        static let sheet: CGFloat = 40
        /// An app icon in the app detail header.
        static let header: CGFloat = 48
        /// A status dot.
        static let dot: CGFloat = 8
        /// The dot on a folded group that holds the item ⌘K runs.
        static let dotSmall: CGFloat = 6
        /// A numbered hit badge.
        static let badge: CGFloat = 16
    }

    /// Menu rows hang under their group bar: the guide line runs under the chevron, and a row's
    /// text starts where the group's title does.
    enum Indent {
        static let chevron: CGFloat = 16
        /// Leading edge of the guide line: centred under the chevron.
        static let guide: CGFloat = Space.s + chevron / 2 - Stroke.guide / 2
        /// Leading edge of a row's text: bar padding, chevron, gap.
        static let text: CGFloat = Space.s + chevron + Space.s
    }

    /// Window, column and control sizes.
    enum Layout {
        static let windowMin = CGSize(width: 860, height: 540)
        static let windowDefault = CGSize(width: 960, height: 620)
        static let sidebarMin: CGFloat = 180
        static let sidebarIdeal: CGFloat = 200
        static let sidebarMax: CGFloat = 240
        /// The app list beside the app detail.
        static let appList: CGFloat = 300
        /// The menus search field in the app detail.
        static let menuSearch: CGFloat = 220
        /// The pairing sheet.
        static let sheet = CGSize(width: 600, height: 560)
        static let sheetListMin: CGFloat = 260
        /// The patterns list and the hits panel under it.
        static let patternListMin: CGFloat = 160
        static let hitsMin: CGFloat = 200
        /// A pattern's number.
        static let numberColumn: CGFloat = 20
        /// A menu item's shortcut, right-aligned.
        static let shortcutColumn: CGFloat = 44
        /// The shortcut recorder's button.
        static let recorderMin: CGFloat = 96
        /// How far up the screen the toast sits, as a share of its height (the lower third).
        static let toastRise: CGFloat = 0.18
    }

    /// Fonts that the Dynamic Type styles don't cover. Everything else uses a style (`.callout`,
    /// `.caption`, …).
    enum Font {
        static let sidebarItem = SwiftUI.Font.system(size: 14, weight: .medium)
        static let sidebarSymbol = SwiftUI.Font.system(size: 13, weight: .semibold)
        static let brand = SwiftUI.Font.system(size: 17, weight: .semibold, design: .rounded)
        /// A group bar's chevron.
        static let disclosure = SwiftUI.Font.system(size: 10, weight: .semibold)
        static let toastTitle = SwiftUI.Font.body.weight(.medium)
        static let toastDetail = SwiftUI.Font.subheadline
    }

    /// A sculpted keycap's measurements, small (shortcuts in a row) or large (the route card).
    struct Keycap {
        let font: SwiftUI.Font
        let radius: CGFloat
        /// How far the face sits above the skirt.
        let lift: CGFloat
        let minWidth: CGFloat
        let padding: EdgeInsets
        /// Between the caps of one shortcut.
        let gap: CGFloat

        static let small = Keycap(font: .system(size: 11, weight: .medium, design: .rounded), radius: Radius.keycap,
                                  lift: 2, minWidth: 18, padding: EdgeInsets(top: 1.5, leading: 4, bottom: 1.5, trailing: 4),
                                  gap: Space.xxs)
        static let large = Keycap(font: .system(size: 15, weight: .semibold, design: .rounded), radius: Radius.small,
                                  lift: 3, minWidth: 26, padding: EdgeInsets(top: 4, leading: 7, bottom: 4, trailing: 7),
                                  gap: Space.xs)
    }

    /// Shadows.
    struct Shadow {
        let color: Color
        let radius: CGFloat
        let y: CGFloat

        /// Under a brand keycap's skirt.
        static let keycap = Shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
    }
}

extension View {
    func shadow(_ s: Theme.Shadow) -> some View { shadow(color: s.color, radius: s.radius, y: s.y) }
}
