import AppKit
import CmdKCore
import SwiftUI

struct PairingTarget: Identifiable {
    var id: String { bundleID }
    let bundleID: String
    let name: String
}

/// An app's icon, looked up once per bundle ID.
@MainActor
enum AppIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(for bundleID: String) -> NSImage {
        if let hit = cache[bundleID] { return hit }
        let image: NSImage
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            image = NSWorkspace.shared.icon(for: .application)
        }
        cache[bundleID] = image
        return image
    }
}

struct AppIconView: View {
    let bundleID: String
    let size: CGFloat

    var body: some View {
        Image(nsImage: AppIcons.icon(for: bundleID))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

/// One key drawn as a sculpted keycap: a darker skirt with the top face raised above it.
/// `.brand` is the trigger (ultramarine, like the app icon); `.plain` is any other key.
struct Keycap: View {
    enum Tone { case plain, brand }

    let label: String
    var large = false
    var tone: Tone = .plain

    private var m: Theme.Keycap { large ? .large : .small }

    var body: some View {
        Text(label)
            .font(m.font)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(tone == .brand ? Theme.Brand.legend : Color.primary)
            .frame(minWidth: m.minWidth)
            .padding(m.padding)
            .background { top }
            .padding(.bottom, m.lift)
            .background { skirt }
    }

    @ViewBuilder private var top: some View {
        let shape = Theme.Radius.shape(m.radius)
        switch tone {
        case .brand:
            shape.fill(LinearGradient(colors: [Theme.Brand.light, Theme.Brand.ultramarine], startPoint: .top, endPoint: .bottom))
                .overlay(shape.strokeBorder(Theme.Brand.rim, lineWidth: Theme.Stroke.hairline))
        case .plain:
            shape.fill(.background)
                .overlay(shape.strokeBorder(.separator, lineWidth: Theme.Stroke.hairline))
        }
    }

    @ViewBuilder private var skirt: some View {
        let shape = Theme.Radius.shape(m.radius)
        switch tone {
        case .brand: shape.fill(Theme.Brand.skirt).shadow(Theme.Shadow.keycap)
        case .plain: shape.fill(Theme.Fill.keycapSkirt)
        }
    }
}

/// A shortcut as a row of keycaps: ⇧ ⌘ P.
struct ShortcutKeys: View {
    let shortcut: Shortcut
    var large = false
    var tone: Keycap.Tone = .plain

    var body: some View {
        HStack(spacing: (large ? Theme.Keycap.large : .small).gap) {
            ForEach(Array(Self.keys(shortcut.display).enumerated()), id: \.offset) { _, key in
                Keycap(label: key, large: large, tone: tone)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shortcut.display)
    }

    static func keys(_ display: String) -> [String] {
        let modifiers: Set<Character> = ["⌃", "⌥", "⇧", "⌘"]
        var out: [String] = []
        var rest = Substring(display)
        while let c = rest.first, modifiers.contains(c) {
            out.append(String(c))
            rest = rest.dropFirst()
        }
        if !rest.isEmpty { out.append(String(rest)) }
        return out
    }
}

/// What the trigger does in one app, in plain words and a colour.
struct Outcome {
    enum Kind { case menuItem, shortcut, ownKey, found, missing, unknown }
    let kind: Kind
    let summary: String
    let source: String

    var color: Color {
        switch kind {
        case .menuItem, .found: return Theme.Tint.opens
        case .shortcut: return Theme.Tint.sends
        case .ownKey: return .secondary
        case .missing: return Theme.Tint.attention
        case .unknown: return Theme.Tint.off
        }
    }

    var symbol: String {
        switch kind {
        case .menuItem: return "filemenu.and.selection"
        case .shortcut: return "keyboard"
        case .ownKey: return "arrow.right.circle"
        case .found: return "sparkle.magnifyingglass"
        case .missing: return "exclamationmark.circle"
        case .unknown: return "clock"
        }
    }

    static func of(_ d: Decision, config: EffectiveConfig) -> Outcome {
        let key = config.trigger.display
        let name = { (p: [String]) in PatternMatcher.normalize(p.last ?? "") }
        let rule = { (b: Bool) in b ? "Built-in rule" : "Your rule" }
        switch d.layer {
        case .saved(let b):
            switch d.action {
            case .runMenuPath(let p): return Outcome(kind: .menuItem, summary: "Opens \(name(p))", source: rule(b))
            case .post(let s): return Outcome(kind: .shortcut, summary: "Sends \(s.display)", source: rule(b))
            case .letThrough: return Outcome(kind: .ownKey, summary: "Uses its own \(key)", source: rule(b))
            }
        case .passThrough(let b):
            return Outcome(kind: .ownKey, summary: "Uses its own \(key)", source: rule(b))
        case .pattern(let m):
            let regex = config.patterns.indices.contains(m.patternIndex) ? config.patterns[m.patternIndex].regex : "?"
            let note = d.brokenSavedPath == nil ? "" : " (your saved item is missing)"
            return Outcome(kind: .found, summary: "Opens \(name(m.item.path))",
                           source: "Found by pattern \(m.patternIndex + 1), \(regex)\(note)")
        case .nothingFound:
            return Outcome(kind: .missing, summary: "No palette found",
                           source: d.brokenSavedPath == nil ? "\(key) goes to the app as usual" : "Your saved item is missing")
        case .notReadYet:
            return Outcome(kind: .unknown, summary: "Menus not read yet", source: "Bring the app to the front once")
        case .noFrontApp:
            return Outcome(kind: .unknown, summary: "No app", source: "")
        }
    }
}

/// A search box that looks like one: magnifying glass, rounded field, clear button.
struct SearchField: View {
    @Binding var text: String
    var prompt: String

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(prompt, text: $text).textFieldStyle(.plain)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Clear")
            }
        }
        .padding(.horizontal, Theme.Space.s)
        .padding(.vertical, Theme.Space.xs)
        .background(Theme.Fill.control, in: Theme.Radius.shape(Theme.Radius.medium))
        .overlay(Theme.Radius.shape(Theme.Radius.medium).strokeBorder(.separator, lineWidth: Theme.Stroke.hairline))
    }
}

/// "Edit › Writing Tools › Proofread": parents dimmed, the item itself in full, matches bold.
func menuBreadcrumb(_ path: [String], query: String = "") -> AttributedString {
    let q = query.trimmingCharacters(in: .whitespaces)
    var out = AttributedString()
    for (i, title) in path.enumerated() {
        let isLast = i == path.count - 1
        var part = AttributedString(title)
        part.foregroundColor = isLast ? nil : .secondary
        var start = part.startIndex
        while !q.isEmpty, start < part.endIndex,
              let r = part[start...].range(of: q, options: .caseInsensitive) {
            part[r].font = .callout.bold()
            part[r].foregroundColor = .primary
            start = r.upperBound
        }
        out += part
        if !isLast {
            var sep = AttributedString("  ›  ")
            sep.foregroundColor = .secondary
            out += sep
        }
    }
    return out
}

/// The top of every Settings pane: one line on what the pane is for, with the pane's own controls
/// beside it (a filter, a toggle). The pane's title is in the window's toolbar.
struct PaneHeader<Accessory: View>: View {
    let text: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: Theme.Space.l) {
                Text(text)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                accessory
            }
            .padding(.horizontal, Theme.Space.xl)
            .padding(.vertical, Theme.Space.l)
            Divider()
        }
    }
}

extension PaneHeader where Accessory == EmptyView {
    init(text: String) { self.init(text: text) { EmptyView() } }
}

/// The bottom bar of a pane or a list column: actions on the left, a count or reset on the right.
struct PaneFooter<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: Theme.Space.s) { content }
                .controlSize(.regular)
                .padding(.horizontal, Theme.Space.l)
                .frame(height: Theme.Height.footer)
        }
    }
}

/// A menu item as one row under its group bar: the full path (parents dimmed), anything the row
/// adds (a hit badge, "⌘K runs this", a button), then its shortcut, right-aligned. Used by the app
/// menus and by a pattern's hits, so the two read the same.
struct MenuPathRow<Accessory: View>: View {
    let item: MenuItem
    var query = ""
    /// The item the trigger runs.
    var highlighted = false
    var hovering = false
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Text(menuBreadcrumb(item.path, query: query))
                .foregroundStyle(item.enabled ? Color.primary : Color.secondary)
                .lineLimit(1).truncationMode(.head)
            accessory
            if let s = item.shortcut {
                Text(s.display).foregroundStyle(.secondary)
                    .frame(minWidth: Theme.Layout.shortcutColumn, alignment: .trailing)
            }
        }
        .padding(.leading, Theme.Indent.text)
        .padding(.trailing, Theme.Space.s)
        .frame(minHeight: Theme.Height.row)
        .background(highlighted ? Theme.Fill.selected : hovering ? Theme.Fill.subtle : .clear,
                    in: Theme.Radius.shape(Theme.Radius.small))
        .overlay(alignment: .leading) {
            // Guide line tying the rows to their group.
            Rectangle().fill(Theme.Fill.guide).frame(width: Theme.Stroke.guide).padding(.leading, Theme.Indent.guide)
        }
    }
}

/// "✓ ⌘K runs this": marks the item the trigger runs, in Apps and in Patterns.
struct RunsBadge: View {
    let trigger: String

    var body: some View {
        Label("\(trigger) runs this", systemImage: "checkmark")
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.Tint.opens)
    }
}

/// A small round dot in a state's colour.
struct StatusDot: View {
    let color: Color
    var small = false

    var body: some View {
        let size = small ? Theme.Icon.dotSmall : Theme.Icon.dot
        Circle().fill(color).frame(width: size, height: size)
    }
}

extension CmdKStatus {
    /// Green when on, grey when paused, orange on any trouble.
    var tint: Color {
        switch self {
        case .on: return Theme.Tint.ok
        case .paused: return Theme.Tint.off
        default: return Theme.Tint.attention
        }
    }
}
