import Foundation
import Testing
@testable import CmdKCore

@Test func menuTextRendersTreeWithMarks() {
    let t = tree(spec(["Slack", "About Slack"]), spec(["View", "Command Palette…"], shortcut: Shortcut(keyCode: 35, modifiers: [.shift, .command])),
                 spec(["View", "Old"], enabled: false))
    let e = CacheEntry(bundleID: "com.x", version: "1.2 (3)", tree: t, itemCount: 5, readMilliseconds: 12,
                       lookup: PatternMatcher.best(in: t, patterns: Defaults.patterns), readAt: Date(timeIntervalSince1970: 0), name: "X")
    let text = MenuText.render(e, patterns: Defaults.patterns)
    #expect(text.hasPrefix("X (com.x) version 1.2 (3)"))
    #expect(text.contains("\n  View\n    Command Palette…  ⇧⌘P  [#1]  ★\n    Old  (disabled)\n"))
}

@Test func menuTextFileNameIsSafe() {
    #expect(MenuText.fileName(name: "A/B: C", bundleID: "com.x") == "A-B- C [com.x].txt")
}

@Test func cacheWritesTextFilePerApp() async throws {
    let dir = tmp("menus")
    let c = MenuCache(reader: FakeReader(tree: tree(["X", "About"], ["View", "Command Palette"])), patterns: Defaults.patterns,
                      fileURL: nil, textDirectory: dir)
    await c.refreshIfStale(app())
    c.flush()
    let text = try String(contentsOf: dir.appendingPathComponent("X [x.app].txt"), encoding: .utf8)
    #expect(text.contains("Command Palette  [#1]  ★"))
}

@Test func cacheKeepsNamesAndListsClosedApps() async {
    let c = MenuCache(reader: FakeReader(tree: tree(["X", "About"], ["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app())
    #expect(c.entry(for: "x.app")?.name == "X")
    #expect(c.allEntries().map(\.bundleID) == ["x.app"])
}

@Test func fillMissingNamesNamesOldEntries() throws {
    let url = tmp("cache.json")
    let e = CacheEntry(bundleID: "com.x", version: "1", tree: tree(["X", "About"], ["File", "New"]), itemCount: 4,
                       readMilliseconds: 1, lookup: .nothingFound)
    try write(String(decoding: JSONEncoder().encode(["com.x": e]), as: UTF8.self), to: url)
    let c = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: url)
    c.fillMissingNames { $0 == "com.x" ? "X App" : $0 }
    #expect(c.entry(for: "com.x")?.name == "X App")
}
