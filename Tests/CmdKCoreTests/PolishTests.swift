import Foundation
import Testing
@testable import CmdKCore

// M5: saved menu paths survive an added or dropped "…".
@Test func savedPathToleratesEllipsisChanges() {
    let t = tree(["View", "Command Palette…"])
    #expect(t.item(at: ["View", "Command Palette"])?.title == "Command Palette…")
    #expect(tree(["View", "Command Palette"]).item(at: ["View", "Command Palette..."]) != nil)
}

@Test func exactTitleBeatsLooseMatch() {
    let t = tree(["File", "Open…"], ["File", "Open"])
    #expect(t.item(at: ["File", "Open"])?.title == "Open")
}

@Test func menuTitlePickWorksOnAnyElement() {
    let titles = ["New", "Open...", "Close"]
    #expect(MenuTitle.pick(titles, matching: "Open…", title: { $0 }) == "Open...")
    #expect(MenuTitle.pick(titles, matching: "Save", title: { $0 }) == nil)
}

@Test func resolverKeepsSavedPathWhenOnlyEllipsisChanged() {
    let cache = cacheEntry("com.mitchellh.ghostty", paths: [["View", "Command Palette…"]], patterns: Defaults.patterns)
    let d = Resolver.decide(bundleID: "com.mitchellh.ghostty", config: cfg(), cache: cache)
    #expect(d.layer == .saved(builtIn: true))
    #expect(d.brokenSavedPath == nil)
}

// M7: launchAtLogin isn't kept in config.json (macOS owns it); old files still load.
@Test func launchAtLoginNotWrittenButOldFilesLoad() throws {
    let json = String(decoding: try JSONEncoder().encode(UserConfig(showFallThroughToast: false)), as: UTF8.self)
    #expect(!json.contains("launchAtLogin"))
    let old = try JSONDecoder().decode(UserConfig.self, from: Data(#"{"launchAtLogin":true,"showFallThroughToast":false}"#.utf8))
    #expect(old.showFallThroughToast == false)
}

// M3: the menu bar shows why the trigger isn't working.
@Test func statusExplainsEachProblem() {
    #expect(CmdKStatus(hasPermission: true, tapRunning: true, secureInputApp: nil, paused: false) == .on)
    #expect(CmdKStatus(hasPermission: false, tapRunning: true, secureInputApp: nil, paused: false) == .needsPermission)
    #expect(CmdKStatus(hasPermission: true, tapRunning: false, secureInputApp: nil, paused: false) == .tapOff)
    #expect(CmdKStatus(hasPermission: true, tapRunning: true, secureInputApp: "1Password", paused: false) == .secureInput("1Password"))
    #expect(CmdKStatus(hasPermission: true, tapRunning: true, secureInputApp: nil, paused: true) == .paused)
    #expect(!CmdKStatus.secureInput(nil).isOK)
    #expect(CmdKStatus.secureInput("Ghostty").message(trigger: .cmdK) == "⌘K is blocked: Ghostty has Secure Keyboard Entry on")
    #expect(CmdKStatus.secureInput(nil).message(trigger: .cmdK) == "⌘K is blocked: a password field has Secure Input on")
}

// Menu UX: one line saying what the trigger does in the front app.
@Test func frontAppSummaryLines() {
    let k = Shortcut.cmdK
    let found = PatternMatch(patternIndex: 0, item: leaf(["View", "Command Palette"]))
    #expect(MenuSummary.line(Decision(action: .runMenuPath(["View", "Command Palette"]), layer: .saved(builtIn: true)), trigger: k)
            == "⌘K opens View › Command Palette")
    #expect(MenuSummary.line(Decision(action: .post(Shortcut(keyCode: 35, modifiers: .command)), layer: .saved(builtIn: false)), trigger: k)
            == "⌘K sends ⌘P")
    #expect(MenuSummary.line(Decision(action: .runMenuPath(found.item.path), layer: .pattern(found)), trigger: k)
            == "⌘K opens View › Command Palette (found)")
    #expect(MenuSummary.line(Decision(action: .letThrough, layer: .passThrough(builtIn: true)), trigger: k)
            == "⌘K goes to the app (its own palette)")
    #expect(MenuSummary.line(Decision(action: .letThrough, layer: .nothingFound), trigger: k) == "No palette found: ⌘K goes to the app")
    #expect(MenuSummary.line(Decision(action: .letThrough, layer: .notReadYet), trigger: k) == "Menus not read yet: ⌘K goes to the app")
}

// Menu UX: a pause switch.
@Test func pausedHandlerLetsTriggerThrough() {
    var ran = 0
    let cache = MenuCache(reader: FakeReader(tree: tree(["X", "About"], ["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: nil)
    let h = KeyHandler(cache: cache, config: cfg(), run: { _, _, _ in ran += 1 })
    h.setFrontApp(pid: 3, bundleID: "com.sublimetext.4")
    h.setPaused(true)
    #expect(!h.handle(down(40, .command)))
    _ = h.handle(up(40, .command))
    h.setPaused(false)
    #expect(h.handle(down(40, .command)))
    #expect(ran == 1)
}
