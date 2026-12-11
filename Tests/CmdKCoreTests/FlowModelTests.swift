import Testing
@testable import CmdKCore

let vsP = Shortcut(keyCode: 35, modifiers: [.shift, .command])

@Test func reasonSavedShortcut() {
    #expect(FlowModel.reason(for: Decision(action: .post(vsP), layer: .saved(builtIn: false)), config: cfg()) == "Layer 1: saved shortcut ⇧⌘P")
    #expect(FlowModel.reason(for: Decision(action: .post(vsP), layer: .saved(builtIn: true)), config: cfg()) == "Layer 1: saved shortcut ⇧⌘P (built-in)")
}

@Test func reasonSavedMenuPath() {
    let d = Decision(action: .runMenuPath(["View", "Command Palette…"]), layer: .saved(builtIn: false))
    #expect(FlowModel.reason(for: d, config: cfg()) == "Layer 1: saved menu path View › Command Palette…")
}

@Test func reasonPassThrough() {
    #expect(FlowModel.reason(for: Decision(action: .letThrough, layer: .passThrough(builtIn: false)), config: cfg()) == "Layer 2: pass through")
    #expect(FlowModel.reason(for: Decision(action: .letThrough, layer: .passThrough(builtIn: true)), config: cfg()) == "Layer 2: pass through (built-in)")
}

@Test func reasonPattern() {
    let m = PatternMatch(patternIndex: 0, item: leaf(["View", "Command Palette…"]))
    let d = Decision(action: .runMenuPath(m.item.path), layer: .pattern(m))
    #expect(FlowModel.reason(for: d, config: cfg()) == #"Layer 3: pattern #1 command\s*palette → View › Command Palette…"#)
}

@Test func reasonNothingAndNotRead() {
    #expect(FlowModel.reason(for: Decision(action: .letThrough, layer: .nothingFound), config: cfg()) == "No palette found: ⌘K passes through")
    #expect(FlowModel.reason(for: Decision(action: .letThrough, layer: .notReadYet), config: cfg()) == "Menus not read yet: ⌘K passes through")
    let opt = cfg(trigger: Shortcut(keyCode: 49, modifiers: .option))
    #expect(FlowModel.reason(for: Decision(action: .letThrough, layer: .nothingFound), config: opt) == "No palette found: ⌥Space passes through")
}

@Test func reasonBrokenPathAppended() {
    let d = Decision(action: .letThrough, layer: .nothingFound, brokenSavedPath: ["View", "Gone"])
    #expect(FlowModel.reason(for: d, config: cfg()) == "No palette found: ⌘K passes through — saved path View › Gone is missing")
}

@Test func rowsComeFromCache() async {
    let cache = MenuCache(reader: FakeReader(tree: tree(["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: nil)
    let a = app(bundleID: "b.app"); let broken = AppIdentity(pid: 2, bundleID: "a.app", version: "1", name: "A")
    await cache.refreshIfStale(a)
    let rows = FlowModel.rows(apps: [a, broken], config: cfg(), cache: cache)
    #expect(rows.map(\.id) == ["a.app", "b.app"])
    #expect(rows[1].itemCount == 2 && rows[1].readMilliseconds != nil)
    #expect(rows[1].reason.hasPrefix("Layer 3"))
    #expect(rows[0].reason == "Menus not read yet: ⌘K passes through")
}
