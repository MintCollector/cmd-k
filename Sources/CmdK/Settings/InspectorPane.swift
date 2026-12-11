import AppKit
import CmdKCore
import SwiftUI

/// What CmdK sees right now: the app it acts for, who has the keyboard, the live checks, the last
/// trigger and the app's live menus. "Lock in 3 s" freezes it, so a launcher can be opened first.
struct InspectorPane: View {
    @EnvironmentObject var controller: AppController
    /// Snapshots: show this reading instead of live ones.
    var fixed: InspectorReading?
    var fixedTrigger: TriggerRecord?
    @State private var lock: LockState

    init(fixed: InspectorReading? = nil, fixedTrigger: TriggerRecord? = nil, locked: Bool = false) {
        self.fixed = fixed
        self.fixedTrigger = fixedTrigger
        _lock = State(initialValue: locked && fixed != nil ? .locked(fixed!, fixedTrigger) : .live)
    }

    enum LockState: Equatable {
        case live
        case counting(Int)
        case locked(InspectorReading, TriggerRecord?)
    }

    private var reading: InspectorReading? {
        if case .locked(let r, _) = lock { return r }
        return fixed ?? controller.inspector
    }

    private var lastTrigger: TriggerRecord? {
        if case .locked(_, let t) = lock { return t }
        return fixed != nil ? fixedTrigger : controller.lastTrigger
    }

    var body: some View {
        let key = controller.config.trigger.display
        VStack(spacing: 0) {
            PaneHeader(text: headerText(key)) { lockControls }
            if let reading {
                Form {
                    wouldSection(reading, key: key)
                    frontSection(reading)
                    keyboardSection(reading, key: key)
                    lastSection(key: key)
                    menusSection(reading, key: key)
                }
                .formStyle(.grouped)
            } else {
                ContentUnavailableView("Reading…", systemImage: "scope",
                                       description: Text("Looking at the app in front."))
                    .frame(maxHeight: .infinity)
            }
        }
        .onAppear { if fixed == nil { controller.startInspecting() } }
        .onDisappear { if fixed == nil { controller.stopInspecting() } }
    }

    private func headerText(_ key: String) -> String {
        if case .locked(let r, _) = lock {
            return "Locked at \(r.readAt.formatted(date: .omitted, time: .standard)). Unlock to see it live again."
        }
        return "What Cmd-K sees right now, and what \(key) would do. Live while this pane is open."
    }

    // MARK: Lock

    @ViewBuilder private var lockControls: some View {
        HStack(spacing: Theme.Space.s) {
            if case .locked = lock {
                Label("Locked", systemImage: "lock.fill").font(.callout.weight(.medium)).foregroundStyle(Theme.Tint.attention)
            }
            Button(lockTitle) { toggleLock() }
                .help("Counts down 3 seconds, then freezes this screen. Open a launcher or switch apps meanwhile.")
        }
    }

    private var lockTitle: String {
        switch lock {
        case .live: return "Lock in 3 s"
        case .counting(let n): return "Locking in \(n)…"
        case .locked: return "Unlock"
        }
    }

    private func toggleLock() {
        switch lock {
        case .live:
            lock = .counting(3)
            Task { @MainActor in
                for n in [2, 1, 0] {
                    try? await Task.sleep(for: .seconds(1))
                    guard case .counting = lock else { return }
                    if n > 0 {
                        lock = .counting(n)
                    } else if let r = fixed ?? controller.inspector {
                        lock = .locked(r, fixed != nil ? fixedTrigger : controller.lastTrigger)
                    } else {
                        lock = .live
                    }
                }
            }
        case .counting, .locked:
            lock = .live
        }
    }

    // MARK: Sections

    private func wouldSection(_ r: InspectorReading, key: String) -> some View {
        Section("\(key) would") {
            Label {
                Text(r.summary(config: controller.config)).fontWeight(.medium)
            } icon: {
                summaryIcon(r)
            }
            if let front = r.frontApp, let decision = r.decision, decision.action != .letThrough {
                checkRow("Keyboard", passed: r.facts.keyboardPid.map { $0 == front.pid },
                         detail: r.ownKeyboard ? "\(front.name), once you leave Settings"
                             : r.facts.keyboardPid == nil ? "Can't tell" : (r.keyboardName ?? "Another app"))
                checkRow("Window", passed: r.facts.hasWindow,
                         detail: r.facts.hasWindow == nil ? "Can't tell" : windowText(r.frontWindow))
                if case .runMenuPath(let path) = decision.action {
                    checkRow("Menu item", passed: r.facts.item.map { $0 == .enabled },
                             detail: menuPathText(path) + " · " + itemText(r.facts.item))
                }
            }
        }
    }

    @ViewBuilder private func summaryIcon(_ r: InspectorReading) -> some View {
        if case .resend? = r.verdict {
            Image(systemName: "arrow.right.circle").foregroundStyle(.secondary)
        } else if let d = r.decision {
            let outcome = Outcome.of(d, config: controller.config)
            Image(systemName: outcome.symbol).foregroundStyle(outcome.color)
        } else {
            Image(systemName: "questionmark.circle").foregroundStyle(.secondary)
        }
    }

    private func checkRow(_ title: String, passed: Bool?, detail: String) -> some View {
        LabeledContent {
            Text(detail).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
        } label: {
            Label {
                Text(title)
            } icon: {
                switch passed {
                case true?: Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.Tint.ok)
                case false?: Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.Tint.attention)
                case nil: Image(systemName: "questionmark.circle").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func frontSection(_ r: InspectorReading) -> some View {
        Section("App in front") {
            if let front = r.frontApp {
                HStack(spacing: Theme.Space.s) {
                    AppIconView(bundleID: front.bundleID, size: Theme.Icon.list)
                    VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                        Text(front.name)
                        Text(front.bundleID).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                LabeledContent("Focused window") { Text(r.facts.hasWindow == nil ? "Can't tell" : windowText(r.frontWindow)) }
            } else {
                Text("No app in front.").foregroundStyle(.secondary)
            }
        }
    }

    private func keyboardSection(_ r: InspectorReading, key: String) -> some View {
        Section {
            LabeledContent("App") {
                HStack(spacing: Theme.Space.xs) {
                    if r.keyboardElsewhere {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.Tint.attention)
                    }
                    Text(r.keyboardPid == nil ? "Can't tell" : (r.keyboardName ?? "pid \(r.keyboardPid!)"))
                }
            }
            LabeledContent("Window") { Text(windowText(r.keyboardWindow)) }
        } header: {
            Text("Keyboard")
        } footer: {
            if r.keyboardElsewhere, let front = r.frontApp {
                Text("\(r.keyboardName ?? "Another app") has the keyboard, not \(front.name), so \(key) goes to it.")
                    .foregroundStyle(.secondary)
            } else if r.ownKeyboard, let front = r.frontApp {
                Text("This window has the keyboard now. \(key) is shown as it goes once you're back in \(front.name).")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func lastSection(key: String) -> some View {
        Section("Last \(key)") {
            if let t = lastTrigger {
                LabeledContent(t.at.formatted(date: .omitted, time: .standard)) { Text(describe(t)) }
                LabeledContent("Checked in") { Text(String(format: "%.2f ms", t.checkMilliseconds)) } // design-ok: text format
            } else {
                Text("Not pressed yet. Press \(key) in any app; this shows what happened.").foregroundStyle(.secondary)
            }
        }
    }

    private func menusSection(_ r: InspectorReading, key: String) -> some View {
        let runs = runsPath(r.decision)
        return Section(r.frontApp.map { "\($0.name)'s menus, live" } ?? "Menus") {
            if let error = r.menusError {
                Text(error).foregroundStyle(.secondary)
            }
            ForEach(MenuOutline.groups(r.menus, query: ""), id: \.title) { group in
                Text(group.title).font(.headline)
                ForEach(group.items, id: \.path) { item in
                    MenuPathRow(item: item, highlighted: item.path == runs) {
                        if item.path == runs { RunsBadge(trigger: key) }
                        if !item.enabled { Text("Greyed out").font(.caption).foregroundStyle(.secondary) }
                    }
                    .opacity(item.enabled ? 1 : Theme.Fade.dimmed)
                }
            }
        }
    }

    // MARK: Text

    private func runsPath(_ d: Decision?) -> [String]? {
        if case .runMenuPath(let p)? = d?.action { return p }
        return nil
    }

    private func windowText(_ w: WindowInfo?) -> String {
        guard let w else { return "None" }
        let title = w.title.isEmpty ? "Untitled" : w.title
        return w.role.isEmpty ? title : "\(title) · \(w.role.replacingOccurrences(of: "AX", with: ""))"
    }

    private func itemText(_ s: ItemState?) -> String {
        switch s {
        case .enabled?: return "Enabled"
        case .disabled?: return "Greyed out"
        case .missing?: return "Gone"
        case nil: return "Can't tell"
        }
    }

    private func menuPathText(_ p: [String]) -> String { p.joined(separator: " › ") }

    private func describe(_ t: TriggerRecord) -> String {
        let app = t.appName ?? "the app"
        if case .resend(let r) = t.verdict { return LiveCheck.explain(r, app: app, keyboardApp: t.keyboardName) }
        switch t.action {
        case .letThrough: return "Went to \(app) as usual"
        case .post(let s): return "Sent \(s.display) to \(app)"
        case .runMenuPath(let p): return "Opened \(PatternMatcher.normalize(p.last ?? ""))"
        }
    }
}
