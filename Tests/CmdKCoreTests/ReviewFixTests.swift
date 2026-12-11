import Foundation
import Testing
@testable import CmdKCore

// C1: a file that failed to load is never overwritten by an ordinary save.
@Test func updateRefusesBrokenFile() throws {
    let url = tmp("c.json"); let broken = #"{"entries":{"a":"passthrough"}}"#
    try write(broken, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    #expect(throws: ConfigStore.BrokenFile.self) { try store.update { $0.entries["b"] = .passThrough } }
    #expect(try String(contentsOf: url, encoding: .utf8) == broken)
}

@Test func replaceBrokenFileBacksItUp() throws {
    let url = tmp("c.json"); let broken = "{ nope"
    try write(broken, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    let backup = try store.replaceBrokenFile(with: UserConfig(entries: ["b": .passThrough]))
    #expect(try String(contentsOf: backup, encoding: .utf8) == broken)
    let again = ConfigStore(fileURL: url); again.load()
    #expect(again.user.entries == ["b": .passThrough] && again.loadError == nil)
}

// I6: hand edits made while the app runs survive the next settings change.
@Test func updateKeepsHandEdits() throws {
    let url = tmp("c.json")
    let store = ConfigStore(fileURL: url); store.load()
    try store.update { $0.entries["a"] = .passThrough }
    try write(#"{"entries":{"a":"passThrough","hand":"passThrough"}}"#, to: url)
    try store.update { $0.entries["b"] = .passThrough }
    let again = ConfigStore(fileURL: url); again.load()
    #expect(Set(again.user.entries.keys) == ["a", "hand", "b"])
}

// I3: a lost key-up must not eat the next plain press of that key.
@Test func freshKeyDownClearsStaleHold() {
    let g = TriggerGate(trigger: .cmdK)
    #expect(g.handle(down(40, .command)) { true })
    // key-up lost (tap disabled); the user now types a plain "k"
    #expect(!g.handle(down(40, [])) { Issue.record(); return true })
}

@Test func resetForgetsHold() {
    let g = TriggerGate(trigger: .cmdK)
    _ = g.handle(down(40, .command)) { true }
    g.reset()
    #expect(!g.handle(up(40, .command)) { true })
}

// I5: a cache loaded from disk uses the current patterns.
@Test func loadedCacheUsesCurrentPatterns() async {
    let url = tmp("cache.json")
    let first = MenuCache(reader: FakeReader(tree: tree(["App"], ["Go", "Quick Open"])), patterns: [Pattern(regex: "nothing")], fileURL: url)
    await first.refreshIfStale(app())
    first.flush()
    let second = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: url)
    #expect(second.entry(for: "x.app")?.lookup != .nothingFound)
}

// I2: a tree with nothing but the app menu is not trusted (the reader throws on it).
@Test func appMenuOnlyTreeIsRejected() throws {
    #expect(throws: MenuTreeError.self) { try MenuTreeCheck.validate(tree(["CmdK", "Quit"])) }
    #expect(throws: MenuTreeError.self) { try MenuTreeCheck.validate([]) }
    try MenuTreeCheck.validate(tree(["App", "About"], ["File", "New"]))
}

// No palette found yet → look again on every activation.
@Test func nothingFoundIsRereadEveryTime() async {
    let clock = Clock(Date(timeIntervalSince1970: 0))
    let r = FakeReader(tree: tree(["App", "About"], ["File", "New"]))
    let c = MenuCache(reader: r, patterns: Defaults.patterns, fileURL: nil, now: { clock.now })
    await c.refreshIfStale(app())
    clock.now += 5
    await c.refreshIfStale(app())
    #expect(r.calls == 2)
}

final class Clock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

// I1: the key handler decides from its own snapshot (front app, config), never from AppKit.
@Test func keyHandlerUsesSnapshot() async {
    var ran: [(Action, Int32)] = []
    let cache = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: nil)
    let h = KeyHandler(cache: cache, config: cfg()) { action, pid, _ in ran.append((action, pid)) }
    #expect(!h.handle(down(40, .command)))            // no front app
    h.setFrontApp(pid: 7, bundleID: "com.microsoft.VSCode")
    #expect(h.handle(down(40, .command)))
    #expect(ran.count == 1 && ran[0].1 == 7)
    _ = h.handle(up(40, .command))
    h.update(config: cfg(trigger: Shortcut(keyCode: 49, modifiers: .option)))
    #expect(!h.handle(down(40, .command)))            // ⌘K is no longer the trigger
    #expect(h.handle(down(49, .option)))
}

@Test func keyHandlerPassesWhenFrontAppCleared() {
    let cache = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: nil)
    let h = KeyHandler(cache: cache, config: cfg()) { _, _, _ in Issue.record("ran") }
    h.setFrontApp(pid: 7, bundleID: "com.microsoft.VSCode")
    h.setFrontApp(pid: nil, bundleID: nil)               // e.g. our own settings window is in front
    #expect(!h.handle(down(40, .command)))
}
