import Foundation
import Testing
@testable import CmdKCore

struct AXTimeout: Error {}

final class FakeReader: MenuReading, @unchecked Sendable {
    let result: Result<[MenuItem], Error>
    private let lock = NSLock()
    private var _calls = 0
    var calls: Int { lock.withLock { _calls } }
    init(tree: [MenuItem]) { result = .success(tree) }
    init(error: Error) { result = .failure(error) }
    func readTree(pid: Int32) throws -> [MenuItem] {
        lock.withLock { _calls += 1 }
        return try result.get()
    }
}

func app(version: String = "1", bundleID: String = "x.app") -> AppIdentity {
    AppIdentity(pid: 42, bundleID: bundleID, version: version, name: "X")
}

// Once found, a palette is locked in; only Read Menus Again changes it.
@Test func foundPaletteIsLockedIn() async {
    let r = FakeReader(tree: tree(["View", "Command Palette"]))
    let c = MenuCache(reader: r, patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app(version: "1")); await c.refreshIfStale(app(version: "1"))
    await c.refreshIfStale(app(version: "2"))
    #expect(r.calls == 1)
}

@Test func forceRefreshAlwaysReads() async {
    let r = FakeReader(tree: tree(["View", "Command Palette"]))
    let c = MenuCache(reader: r, patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app()); await c.forceRefresh(app())
    #expect(r.calls == 2)
}

@Test func lookupComputedOnRead() async {
    let c = MenuCache(reader: FakeReader(tree: tree(["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app())
    let e = c.entry(for: "x.app")
    guard case .found(let m)? = e?.lookup else { Issue.record("no lookup"); return }
    #expect(m.patternIndex == 0)
    #expect(e?.itemCount == 2)
}

@Test func patternChangeRecomputesWithoutReading() async {
    let r = FakeReader(tree: tree(["Go", "Quick Open"]))
    let c = MenuCache(reader: r, patterns: [Pattern(regex: "palette")], fileURL: nil)
    await c.refreshIfStale(app())
    #expect(c.entry(for: "x.app")?.lookup == .nothingFound)
    c.setPatterns(Defaults.patterns)
    #expect(c.entry(for: "x.app")?.lookup != .nothingFound)
    #expect(r.calls == 1)
}

@Test func failedReadStoresNothingAndKeepsError() async {
    let c = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app())
    #expect(c.entry(for: "x.app") == nil)
    #expect(c.lastError(for: "x.app") != nil)
}

@Test func failedRereadKeepsPreviousEntry() async {
    let url = tmp("cache.json")
    let good = MenuCache(reader: FakeReader(tree: tree(["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: url)
    await good.refreshIfStale(app())
    good.flush()
    let bad = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: url)
    await bad.forceRefresh(app())
    #expect(bad.entry(for: "x.app") != nil)
    #expect(bad.lastError(for: "x.app") != nil)
}

@Test func persistsAcrossInstances() async {
    let url = tmp("cache.json")
    let c = MenuCache(reader: FakeReader(tree: tree(["View", "Command Palette"])), patterns: Defaults.patterns, fileURL: url)
    await c.refreshIfStale(app())
    c.flush()
    let again = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: url)
    #expect(again.entry(for: "x.app") != nil)
}

@Test func corruptCacheFileIgnored() throws {
    let url = tmp("cache.json")
    try write("garbage", to: url)
    let c = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: url)
    #expect(c.entry(for: "x.app") == nil)
}

/// Returns its trees in turn, then repeats the last.
final class SequenceReader: MenuReading, @unchecked Sendable {
    private let lock = NSLock()
    private var trees: [[MenuItem]]
    init(_ trees: [[MenuItem]]) { self.trees = trees }
    func readTree(pid: Int32) throws -> [MenuItem] {
        lock.withLock { trees.count > 1 ? trees.removeFirst() : trees[0] }
    }
}

@Test func rereadFindsPaletteWhenNoneBefore() async {
    let c = MenuCache(reader: SequenceReader([tree(["Code", "Quit"]), tree(["View", "Command Palette"])]),
                      patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app())
    #expect(c.entry(for: "x.app")?.lookup == .nothingFound)
    await c.forceRefresh(app())
    #expect(c.entry(for: "x.app")?.lookup != .nothingFound)
}

@Test func readMenusAgainReplacesALockedPalette() async {
    let c = MenuCache(reader: SequenceReader([tree(["View", "Command Palette"]), tree(["Go", "Command Palette"])]),
                      patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app())
    await c.forceRefresh(app())
    guard case .found(let m)? = c.entry(for: "x.app")?.lookup else { Issue.record("no palette"); return }
    #expect(m.item.path == ["Go", "Command Palette"])
}

// VS Code's menu bar is half-built just after it comes to the front: a read that finds no
// palette tries once more after a pause.
@Test func readWithoutPaletteTriesOnceMore() async {
    let r = SequenceReader([tree(["Code", "Quit"]), tree(["View", "Command Palette"])])
    let c = MenuCache(reader: r, patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app(), retryAfter: .zero)
    #expect(c.entry(for: "x.app")?.lookup != .nothingFound)
}

@Test func appWithNoPaletteIsReadTwiceOnly() async {
    let r = FakeReader(tree: tree(["Code", "Quit"]))
    let c = MenuCache(reader: r, patterns: Defaults.patterns, fileURL: nil)
    await c.refreshIfStale(app(), retryAfter: .zero)
    #expect(r.calls == 2)
    #expect(c.entry(for: "x.app")?.lookup == .nothingFound)
}
