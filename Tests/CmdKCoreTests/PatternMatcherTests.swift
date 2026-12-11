import Testing
@testable import CmdKCore

@Test func earlierPatternWinsWhereverItSits() {
    let t = tree(["Go", "All Commands"], ["View", "Command Palette…"])
    #expect(PatternMatcher.best(in: t, patterns: Defaults.patterns)
            == .found(PatternMatch(patternIndex: 0, item: leaf(["View", "Command Palette…"]))))
}

@Test func ellipsisStrippedAndCaseIgnored() {
    #expect(PatternMatcher.normalize("Command Palette…") == "Command Palette")
    #expect(PatternMatcher.normalize("Open Quickly...") == "Open Quickly")
    #expect(PatternMatcher.best(in: tree(["File", "OPEN QUICKLY..."]), patterns: Defaults.patterns) != .nothingFound)
}

@Test func jumpToSelectionIsNotAPalette() {
    #expect(PatternMatcher.best(in: tree(["Edit", "Find", "Jump to Selection"]), patterns: Defaults.patterns) == .nothingFound)
}

@Test func ambiguousPatternPicksNothing() {
    let t = tree(spec(["A", "B", "Command Palette"]), spec(["C", "Command Palette"], enabled: false), spec(["D", "Command Palette"]))
    #expect(PatternMatcher.best(in: t, patterns: Defaults.patterns) == .nothingFound)
}

@Test func ambiguousPatternSkipsToNext() {
    let t = tree(["View", "Command Palette"], ["Go", "Command Palette"], ["Help", "Show All Commands"])
    guard case .found(let m) = PatternMatcher.best(in: t, patterns: Defaults.patterns) else { Issue.record("nothing found"); return }
    #expect(m.patternIndex == 2)
    #expect(m.item.path == ["Help", "Show All Commands"])
}

@Test func blankPatternNeverPicks() {
    guard case .found(let m) = PatternMatcher.best(in: tree(["View", "Command Palette"]),
                                                   patterns: [Pattern(regex: "  "), Pattern(regex: "palette")])
    else { Issue.record("nothing found"); return }
    #expect(m.patternIndex == 1)
}

@Test func strictIsPlainRegex() {
    let t = tree(["View", "Command Palette…"])
    let found = { (r: String) in PatternMatcher.best(in: t, patterns: [Pattern(regex: r)], easy: false) != .nothingFound }
    #expect(!found("palette"))          // case matters
    #expect(found("Palette"))           // still matches anywhere
    #expect(found("^Com"))              // anchors are yours to add
    #expect(!found("^om"))
    #expect(found("^.om"))
    #expect(found("(?i)palette"))       // and (?i) turns case back off
    #expect(PatternMatcher.best(in: t, patterns: [Pattern(regex: "palette")], easy: true) != .nothingFound)
}

@Test func disabledItemStillWinsWhenOnlyMatch() {
    let t = tree(spec(["C", "Command Palette"], enabled: false))
    guard case .found(let m) = PatternMatcher.best(in: t, patterns: Defaults.patterns) else { Issue.record("nothing found"); return }
    #expect(m.item.enabled == false)
}

@Test func disabledAndInvalidPatternsSkipped() {
    let pats = [Pattern(regex: "command(", enabled: true), Pattern(regex: "palette", enabled: false), Pattern(regex: "palette")]
    guard case .found(let m) = PatternMatcher.best(in: tree(["View", "Command Palette"]), patterns: pats) else { Issue.record("nothing found"); return }
    #expect(m.patternIndex == 2)
}

@Test func submenusNeverMatch() {
    #expect(PatternMatcher.best(in: tree(["Command Palette", "Open"]), patterns: Defaults.patterns) == .nothingFound)
}

@Test func highlightMapUsesFirstPatternPerItem() {
    let map = PatternMatcher.firstMatchingPattern(by: tree(["View", "Show All Commands"]), patterns: Defaults.patterns)
    #expect(map[["View", "Show All Commands"]] == 2)
}

@Test func flattenedIsDepthFirstMenuOrder() {
    let t = tree(["A", "x"], ["A", "y"], ["B", "z"])
    #expect(t.flattened().map(\.path) == [["A"], ["A", "x"], ["A", "y"], ["B"], ["B", "z"]])
}

@Test func winnerIsLabelledWithTheWinningPattern() {
    let t = tree(["View", "Command Palette"], ["View", "Color Palette"])
    let pats = [Pattern(regex: "palette"), Pattern(regex: "command palette")]
    let map = PatternMatcher.firstMatchingPattern(by: t, patterns: pats)
    #expect(map[["View", "Command Palette"]] == 1)
    #expect(map[["View", "Color Palette"]] == 0)
}
