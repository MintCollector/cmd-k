import Testing
@testable import CmdKCore

private let found = PatternMatch(patternIndex: 0, item: leaf(["View", "Command Palette"]))

@Test func assignedMeansARule() {
    #expect(AppFilter.assigned.includes(Decision(action: .post(.cmdK), layer: .saved(builtIn: true)), running: false))
    #expect(AppFilter.assigned.includes(Decision(action: .letThrough, layer: .passThrough(builtIn: false)), running: true))
    #expect(!AppFilter.assigned.includes(Decision(action: .runMenuPath(found.item.path), layer: .pattern(found)), running: true))
}

@Test func noPaletteMeansNothingRuns() {
    #expect(AppFilter.noPalette.includes(Decision(action: .letThrough, layer: .nothingFound), running: false))
    #expect(AppFilter.noPalette.includes(Decision(action: .letThrough, layer: .notReadYet), running: true))
    #expect(!AppFilter.noPalette.includes(Decision(action: .letThrough, layer: .passThrough(builtIn: true)), running: true))
    // A broken saved item that fell back to a pattern still works, so it isn't "no palette".
    #expect(!AppFilter.noPalette.includes(Decision(action: .runMenuPath(found.item.path), layer: .pattern(found), brokenSavedPath: ["X"]), running: true))
}

@Test func openAndAll() {
    let d = Decision(action: .letThrough, layer: .nothingFound)
    #expect(AppFilter.open.includes(d, running: true))
    #expect(!AppFilter.open.includes(d, running: false))
    #expect(AppFilter.all.includes(d, running: false))
    #expect(!AppFilter.open.needsEveryKnownApp && AppFilter.noPalette.needsEveryKnownApp)
}
