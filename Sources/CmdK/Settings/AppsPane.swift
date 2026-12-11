import AppKit
import CmdKCore
import CmdKSystem
import SwiftUI

/// Every app CmdK knows, and what the trigger does in each. Pick one to see why and change it.
struct AppsPane: View {
    @EnvironmentObject var controller: AppController
    @State private var selection: String?
    @State private var search = ""
    @AppStorage("appsFilter") private var filter: AppFilter = .open

    /// `selection`: the app to show first; by default the app in front.
    init(selection: String? = nil) { _selection = State(initialValue: selection) }

    /// Running apps plus every app read before or with a rule (closed apps have pid 0), each with its decision.
    private var allRows: [FlowRow] {
        _ = controller.cacheVersion
        var apps = controller.runningApps
        var seen = Set(apps.map(\.bundleID))
        for e in controller.cache.allEntries() where seen.insert(e.bundleID).inserted {
            apps.append(AppIdentity(pid: 0, bundleID: e.bundleID, version: e.version,
                                    name: e.name ?? AppController.displayName(for: e.bundleID)))
        }
        for id in controller.config.entries.keys where seen.insert(id).inserted
            && NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) != nil {
            apps.append(AppIdentity(pid: 0, bundleID: id, version: "", name: AppController.displayName(for: id)))
        }
        return FlowModel.rows(apps: apps, config: controller.config, cache: controller.cache)
    }

    private func filtered(_ all: [FlowRow], _ filter: AppFilter) -> [FlowRow] {
        all.filter { filter.includes($0.decision, running: $0.app.pid != 0) }
            .filter { search.isEmpty || $0.app.name.localizedCaseInsensitiveContains(search)
                      || $0.id.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        let all = allRows
        let rows = filtered(all, filter)
        VStack(spacing: 0) {
        PaneHeader(text: "What \(controller.config.trigger.display) does in each app. Pick one to see why, or change it.") {
            Picker("Show", selection: $filter) {
                ForEach(AppFilter.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                SearchField(text: $search, prompt: "Search apps")
                    .padding(.horizontal, Theme.Space.m)
                    .padding(.vertical, Theme.Space.s)
                if rows.isEmpty {
                    ContentUnavailableView(emptyTitle, systemImage: filter == .noPalette ? "checkmark.circle" : "square.grid.2x2",
                                           description: Text(emptyDetail))
                        .frame(maxHeight: .infinity)
                } else {
                    List(rows, selection: $selection) { row in
                        AppRow(row: row).tag(row.id)
                    }
                    .listStyle(.inset)
                    .alternatingRowBackgrounds(.disabled)
                }
                PaneFooter {
                    Text(rows.count == 1 ? "1 app" : "\(rows.count) apps")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                }
            }
            .frame(width: Theme.Layout.appList)
            Divider()
            Group {
                if let id = selection, let row = all.first(where: { $0.id == id }) {
                    AppDetail(row: row).id(row.id)
                } else {
                    ContentUnavailableView("Pick an app", systemImage: "command",
                                           description: Text("See what \(controller.config.trigger.display) does there, and change it."))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        }
        .onAppear {
            Task { for app in controller.runningApps { await controller.refresh(app) } }
            if selection == nil { selection = controller.menuTargetApp()?.bundleID ?? filtered(allRows, filter).first?.id }
        }
    }
}

private struct AppRow: View {
    @EnvironmentObject var controller: AppController
    let row: FlowRow

    var body: some View {
        let outcome = Outcome.of(row.decision, config: controller.config)
        HStack(spacing: Theme.Space.s) {
            AppIconView(bundleID: row.id, size: Theme.Icon.list)
                .opacity(row.app.pid == 0 ? Theme.Fade.dimmed : 1)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(row.app.name).lineLimit(1)
                Text(outcome.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: Theme.Space.xs)
            if outcome.kind == .missing {
                Image(systemName: "exclamationmark.circle").foregroundStyle(Theme.Tint.attention).help(outcome.source)
            }
        }
        .padding(.vertical, Theme.Space.xxs)
    }
}

extension AppsPane {
    var emptyTitle: String {
        if !search.isEmpty { return "No matches" }
        switch filter {
        case .noPalette: return "Every app has a palette"
        case .assigned: return "No rules yet"
        default: return "No apps"
        }
    }

    var emptyDetail: String {
        if !search.isEmpty { return "No app matches \u{201C}\(search)\u{201D}." }
        switch filter {
        case .noPalette: return "\(controller.config.trigger.display) opens a palette in every app Cmd-K knows."
        case .assigned: return "Pick an app and choose Change\u{2026} to give it a rule."
        default: return ""
        }
    }
}

/// One app: what the trigger does, why, and its menus.
private struct AppDetail: View {
    @EnvironmentObject var controller: AppController
    let row: FlowRow
    @State private var editing = false
    @State private var menuSearch = ""
    @State private var expanded: Set<String> = []

    private var entry: CacheEntry? { controller.cache.entry(for: row.id) }
    private var userRule: Bool { controller.user.entries[row.id] != nil }
    private var key: Shortcut { controller.config.trigger }

    var body: some View {
        let outcome = Outcome.of(row.decision, config: controller.config)
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                header
                route(outcome)
                if let error = row.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.callout).foregroundStyle(Theme.Tint.attention)
                }
                menus
            }
            .padding(Theme.Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $editing) {
            SetPairingSheet(bundleID: row.id, name: row.app.name) { editing = false }
                .environmentObject(controller)
        }
    }

    private var header: some View {
        HStack(spacing: Theme.Space.m) {
            AppIconView(bundleID: row.id, size: Theme.Icon.header)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(row.app.name).font(.title2.weight(.semibold))
                Text(row.app.pid == 0 ? "\(row.id) · not running" : row.id)
                    .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            }
            Spacer()
            Button("Test") { controller.test(app: row.app) }
                .disabled(row.app.pid == 0)
                .help("Bring \(row.app.name) forward and press \(key.display)")
            Menu {
                if case .pattern(let m) = row.decision.layer {
                    Button("Keep This Item") { controller.setEntry(row.id, .menuPath(m.item.path)) }
                }
                Button("Use Its Own \(key.display)") { controller.setEntry(row.id, .passThrough) }
                if userRule {
                    Button(Defaults.entries[row.id] == nil ? "Remove My Rule" : "Back to Built-in Rule") {
                        controller.setEntry(row.id, nil)
                    }
                }
                Divider()
                Button("Read Menus Again") { Task { await controller.refresh(row.app, force: true) } }
                    .disabled(row.app.pid == 0)
                if let url = controller.menusFile(for: row.app) {
                    Button("Open Menus File") { NSWorkspace.shared.open(url) }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            Button("Change…") { editing = true }
                .buttonStyle(.borderedProminent)
        }
    }

    /// The route: trigger keycaps, an arrow, then what happens.
    private func route(_ outcome: Outcome) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.m) {
                ShortcutKeys(shortcut: key, large: true, tone: .brand)
                Image(systemName: "arrow.right").font(.title3.weight(.semibold)).foregroundStyle(.tertiary)
                target(outcome)
            }
            Label(outcome.source, systemImage: outcome.symbol)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Fill.card, in: Theme.Radius.shape(Theme.Radius.large))
    }

    @ViewBuilder private func target(_ outcome: Outcome) -> some View {
        switch row.decision.action {
        case .runMenuPath(let path):
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(PatternMatcher.normalize(path.last ?? "")).font(.title3.weight(.medium))
                Text(path.dropLast().joined(separator: " › ")).font(.callout).foregroundStyle(.secondary)
            }
            if let s = entry?.tree.item(at: path)?.shortcut {
                ShortcutKeys(shortcut: s, large: true).padding(.leading, Theme.Space.xs)
            }
        case .post(let s):
            ShortcutKeys(shortcut: s, large: true)
        case .letThrough:
            switch outcome.kind {
            case .ownKey: Text("\(row.app.name)'s own \(key.display)").font(.title3.weight(.medium))
            case .missing: Text("No palette found").font(.title3.weight(.medium)).foregroundStyle(Theme.Tint.attention)
            default: Text("Not known yet").font(.title3.weight(.medium)).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var menus: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.s) {
                Text("Menus").font(.headline)
                if let e = entry {
                    Text("\(e.itemCount) items").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if let e = entry, menuSearch.isEmpty {
                    ControlGroup {
                        Button { expanded = Set(e.tree.map(\.title)) } label: {
                            Label("Expand All", systemImage: "chevron.down.2")
                        }
                        .help("Open every menu")
                        Button { expanded = [] } label: {
                            Label("Collapse All", systemImage: "chevron.up.2")
                        }
                        .help("Close every menu")
                    }
                    .controlGroupStyle(.navigation)
                    .labelStyle(.iconOnly)
                    .fixedSize()
                }
                SearchField(text: $menuSearch, prompt: "Search menus").frame(width: Theme.Layout.menuSearch)
            }
            if let e = entry {
                MenuTreeView(items: e.tree,
                             hits: PatternMatcher.firstMatchingPattern(by: e.tree, patterns: controller.config.patterns,
                                                                        easy: controller.config.easyMatching),
                             winner: winnerPath, query: menuSearch, expanded: $expanded,
                             trigger: key.display) { path in controller.setEntry(row.id, .menuPath(path)) }
            } else {
                Text(row.app.pid == 0 ? "Open \(row.app.name) to read its menus." : "Not read yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            // Start with the path to the item the trigger runs open, everything else closed.
            if let top = winnerPath?.first { expanded = [top] }
        }
    }

    private var winnerPath: [String]? {
        if case .runMenuPath(let p) = row.decision.action { return p }
        return nil
    }
}

/// An app's menus: one collapsible group per top-level menu, each a flat list of full paths
/// ("Edit › Writing Tools › Proofread"). Searching filters the items and opens every group.
/// Pattern hits carry their number; the item the trigger runs is highlighted.
struct MenuTreeView: View {
    let items: [MenuItem]
    let hits: [[String]: Int]
    let winner: [String]?
    var query = ""
    @Binding var expanded: Set<String>
    /// The trigger's display, for "⌘K runs this".
    let trigger: String
    /// Makes an item the one the trigger runs in this app.
    var onUse: ([String]) -> Void = { _ in }

    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let groups = MenuOutline.groups(items, query: query)
        LazyVStack(alignment: .leading, spacing: Theme.Space.xxs, pinnedViews: []) {
            if searching {
                let count = groups.reduce(0) { $0 + $1.items.count }
                Text(count == 0 ? "No menu items match \u{201C}\(query)\u{201D}." : count == 1 ? "1 item" : "\(count) items")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.bottom, Theme.Space.xs)
            }
            ForEach(groups, id: \.title) { group in
                let open = searching || expanded.contains(group.title)
                GroupHeader(title: group.title, count: group.items.count, isOpen: open,
                            holdsWinner: winner?.first == group.title, canToggle: !searching, trigger: trigger) {
                    withAnimation(.easeOut(duration: 0.15)) {
                        if expanded.contains(group.title) { expanded.remove(group.title) } else { expanded.insert(group.title) }
                    }
                }
                if open {
                    ForEach(group.items, id: \.path) { item in
                        PathRow(item: item, query: query, hit: hits[item.path], isWinner: item.path == winner,
                                trigger: trigger) { onUse(item.path) }
                    }
                }
            }
        }
        .font(.callout)
    }
}

private struct GroupHeader: View {
    let title: String
    let count: Int
    let isOpen: Bool
    let holdsWinner: Bool
    let canToggle: Bool
    let trigger: String
    var toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: "chevron.right")
                .font(Theme.Font.disclosure)
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: Theme.Indent.chevron)
                .opacity(canToggle ? 1 : Theme.Fade.dimmed)
            Text(title).fontWeight(.semibold)
            Text("\(count)").font(.caption).foregroundStyle(.tertiary)
            if holdsWinner && !isOpen {
                StatusDot(color: Theme.Tint.opens, small: true)
                    .help("The item \(trigger) runs is in here")
            }
            Spacer()
        }
        .padding(.horizontal, Theme.Space.s)
        .frame(minHeight: Theme.Height.bar)
        .background((hovering && canToggle ? Theme.Fill.hover : Theme.Fill.subtle),
                    in: Theme.Radius.shape(Theme.Radius.medium))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { if canToggle { toggle() } }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(title), \(count) items, \(isOpen ? "open" : "closed")")
        .padding(.top, Theme.Space.xs)
    }
}

private struct PathRow: View {
    let item: MenuItem
    let query: String
    let hit: Int?
    let isWinner: Bool
    let trigger: String
    var onUse: () -> Void
    @State private var hovering = false

    var body: some View {
        MenuPathRow(item: item, query: query, highlighted: isWinner, hovering: hovering) {
            if let hit { HitBadge(number: hit + 1, isWinner: isWinner) }
            Spacer(minLength: Theme.Space.s)
            if isWinner {
                RunsBadge(trigger: trigger)
            } else if hovering {
                Button("Use for \(trigger)", action: onUse)
                    .controlSize(.small)
                    .help("Make \(trigger) run this item")
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
    }
}

private struct HitBadge: View {
    let number: Int
    let isWinner: Bool

    var body: some View {
        Text("\(number)")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Theme.Tint.onTint)
            .frame(minWidth: Theme.Icon.badge, minHeight: Theme.Icon.badge)
            .background(Circle().fill(isWinner ? Theme.Tint.opens : Theme.Tint.patternHit))
            .help("Matches pattern \(number)")
    }
}
