import Testing
@testable import CmdKCore

private func entry(_ id: String, _ specs: ItemSpec...) -> CacheEntry {
    let t = tree(specs: specs)
    return CacheEntry(bundleID: id, version: "1", tree: t, itemCount: t.flattened().count, readMilliseconds: 1,
                      lookup: PatternMatcher.best(in: t, patterns: Defaults.patterns), name: id)
}

private func report(_ index: Int, _ entries: [CacheEntry], patterns: [Pattern] = Defaults.patterns, easy: Bool = true,
                    rule: (String) -> Bool = { _ in false }) -> HitReport {
    PatternMatcher.hits(of: index, patterns: patterns, easy: easy, entries: entries, hasRule: rule)
}

@Test func marksPicksAndBeatenBy() {
    let a = entry("A", spec(["View", "Command Palette"]), spec(["Help", "Show All Commands"]))
    let b = entry("B", spec(["Go", "Show All Commands"]))
    let r = report(2, [a, b])
    #expect(r.apps.map(\.bundleID) == ["A", "B"])
    #expect(r.apps[0].hits.map(\.mark) == [.beatenBy(1)])
    #expect(r.apps[1].hits.map(\.mark) == [.picks])
    #expect(r.hitCount == 2)
    #expect(r.picksCount == 1)
    #expect(r.ambiguousCount == 0)
}

@Test func marksAmbiguousWithCount() {
    let a = entry("A", spec(["View", "Command Palette"]), spec(["Go", "Command Palette"], enabled: false))
    let r = report(0, [a])
    #expect(r.apps[0].hits.map(\.mark) == [.ambiguous(count: 2), .ambiguous(count: 2)])
    #expect(r.ambiguousCount == 1)
    #expect(r.picksCount == 0)
}

@Test func appWithRuleIsMarkedOwnRule() {
    let a = entry("A", spec(["View", "Command Palette"]))
    let r = report(0, [a], rule: { $0 == "A" })
    #expect(r.apps[0].hits.map(\.mark) == [.ownRule])
    #expect(r.picksCount == 0)
}

@Test func disabledPatternShowsHitsMarkedOff() {
    let pats = [Pattern(regex: "palette", enabled: false)]
    let r = report(0, [entry("A", spec(["View", "Command Palette"]))], patterns: pats)
    #expect(r.apps[0].hits.map(\.mark) == [.off])
}

@Test func blankPatternListsEveryLeafAndPicksNothing() {
    let a = entry("A", spec(["View", "Command Palette"]), spec(["File", "Open"]))
    let b = entry("B", spec(["Edit", "Copy"]))
    let r = report(0, [a, b], patterns: [Pattern(regex: "")])
    #expect(r.apps.flatMap(\.hits).map(\.item.path) == [["View", "Command Palette"], ["File", "Open"], ["Edit", "Copy"]])
    #expect(r.apps.flatMap(\.hits).allSatisfy { $0.mark == .browsing })
    #expect(r.picksCount == 0)
}

@Test func invalidRegexReportsItsError() {
    let r = report(0, [entry("A", spec(["View", "Command Palette"]))], patterns: [Pattern(regex: "command(")])
    #expect(r.error != nil)
    #expect(r.apps.isEmpty)
}

@Test func strictModeAppliesToHits() {
    let r = report(0, [entry("A", spec(["View", "Command Palette"]))], patterns: [Pattern(regex: "palette")], easy: false)
    #expect(r.apps.isEmpty)
}

@Test func appsWithoutHitsAreLeftOut() {
    let r = report(0, [entry("A", spec(["File", "Open"])), entry("B", spec(["View", "Command Palette"]))])
    #expect(r.apps.map(\.bundleID) == ["B"])
}

@Test func allHitsMatchesPerPatternReports() {
    let a = entry("A", spec(["View", "Command Palette"]), spec(["Go", "Command Palette"]), spec(["Help", "Show All Commands"]))
    let b = entry("B", spec(["Go", "Show All Commands"]), spec(["File", "Open Quickly…"]))
    let c = entry("C", spec(["View", "Command Palette"]))
    let pats = Defaults.patterns + [Pattern(regex: ""), Pattern(regex: "open", enabled: false), Pattern(regex: "bad(")]
    let rule: (String) -> Bool = { $0 == "C" }
    let all = PatternMatcher.allHits(patterns: pats, easy: true, entries: [a, b, c], hasRule: rule)
    #expect(all == pats.indices.map { PatternMatcher.hits(of: $0, patterns: pats, easy: true, entries: [a, b, c], hasRule: rule) })
}
