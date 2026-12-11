import Testing
@testable import CmdKCore

@Test func letThroughNeedsNoChecks() {
    #expect(LiveCheck.verdict(action: .letThrough, pid: 1, facts: LiveFacts(keyboardPid: 9, hasWindow: false)) == .run)
}

@Test func keyboardElsewhereResends() {
    #expect(LiveCheck.verdict(action: .post(.cmdK), pid: 1, facts: LiveFacts(keyboardPid: 9, hasWindow: true))
            == .resend(.keyboardElsewhere(pid: 9)))
}

@Test func noWindowResends() {
    #expect(LiveCheck.verdict(action: .runMenuPath(["View", "Command Palette…"]), pid: 1,
                              facts: LiveFacts(keyboardPid: 1, hasWindow: false, item: .enabled)) == .resend(.noWindow))
}

@Test func disabledOrMissingItemResends() {
    let a = Action.runMenuPath(["View", "Command Palette…"])
    #expect(LiveCheck.verdict(action: a, pid: 1, facts: LiveFacts(keyboardPid: 1, hasWindow: true, item: .disabled))
            == .resend(.itemDisabled))
    #expect(LiveCheck.verdict(action: a, pid: 1, facts: LiveFacts(keyboardPid: 1, hasWindow: true, item: .missing))
            == .resend(.itemMissing))
}

@Test func keyboardIsCheckedBeforeWindowAndItem() {
    #expect(LiveCheck.verdict(action: .runMenuPath(["A", "B"]), pid: 1,
                              facts: LiveFacts(keyboardPid: 9, hasWindow: false, item: .missing))
            == .resend(.keyboardElsewhere(pid: 9)))
}

@Test func unknownFactsRunAsToday() {
    #expect(LiveCheck.verdict(action: .runMenuPath(["A", "B"]), pid: 1, facts: LiveFacts()) == .run)
    #expect(LiveCheck.verdict(action: .post(.cmdK), pid: 1, facts: LiveFacts(keyboardPid: 1, hasWindow: true)) == .run)
}

@Test func explainNamesTheKeyboardApp() {
    #expect(LiveCheck.explain(.keyboardElsewhere(pid: 9), app: "VS Code", keyboardApp: "Floe")
            == "Goes on to Floe: the keyboard isn't in VS Code")
    #expect(LiveCheck.explain(.keyboardElsewhere(pid: 9), app: "VS Code", keyboardApp: nil)
            == "Goes on to another app: the keyboard isn't in VS Code")
    #expect(LiveCheck.explain(.noWindow, app: "VS Code", keyboardApp: nil)
            == "Goes on to VS Code: no window is open")
    #expect(LiveCheck.explain(.itemDisabled, app: "VS Code", keyboardApp: nil)
            == "Goes on to VS Code: its palette item is greyed out")
    #expect(LiveCheck.explain(.itemMissing, app: "VS Code", keyboardApp: nil)
            == "Goes on to VS Code: its palette item is gone")
}

// Final review I2: read one fact at a time and stop at the first that decides, so a busy front app
// can't hold up the trigger going on to the launcher.
final class Reads: @unchecked Sendable {
    var log: [String] = []
}

private func gather(_ action: Action, kb: Int32?, window: Bool?, item: ItemState?, checkKeyboard: Bool = true,
                    _ reads: Reads) -> LiveFacts {
    LiveCheck.gather(action: action, pid: 1, checkKeyboard: checkKeyboard,
                     keyboard: { reads.log.append("kb"); return kb },
                     window: { reads.log.append("win"); return window },
                     item: { reads.log.append("item"); return item })
}

@Test func gatherStopsWhenKeyboardIsElsewhere() {
    let r = Reads()
    let f = gather(.runMenuPath(["View", "Command Palette"]), kb: 9, window: true, item: .enabled, r)
    #expect(r.log == ["kb"])
    #expect(LiveCheck.verdict(action: .runMenuPath(["View", "Command Palette"]), pid: 1, facts: f) == .resend(.keyboardElsewhere(pid: 9)))
}

@Test func gatherStopsWhenNoWindow() {
    let r = Reads()
    let f = gather(.runMenuPath(["View", "Command Palette"]), kb: 1, window: false, item: .enabled, r)
    #expect(r.log == ["kb", "win"])
    #expect(f.hasWindow == false)
}

@Test func gatherReadsAllWhenEachPasses() {
    let r = Reads()
    let f = gather(.runMenuPath(["View", "Command Palette"]), kb: 1, window: true, item: .disabled, r)
    #expect(r.log == ["kb", "win", "item"])
    #expect(f == LiveFacts(keyboardPid: 1, hasWindow: true, item: .disabled))
}

@Test func gatherReadsNoItemForAShortcut() {
    let r = Reads()
    _ = gather(.post(.cmdK), kb: nil, window: nil, item: .enabled, r)
    #expect(r.log == ["kb", "win"])
}

@Test func gatherReadsNothingForLetThrough() {
    let r = Reads()
    _ = gather(.letThrough, kb: 9, window: false, item: .missing, r)
    #expect(r.log.isEmpty)
}

// Final review: the Test button brings the app forward itself; the keyboard may not have moved yet.
@Test func gatherCanSkipTheKeyboard() {
    let r = Reads()
    let f = gather(.runMenuPath(["View", "Command Palette"]), kb: 9, window: true, item: .enabled, checkKeyboard: false, r)
    #expect(r.log == ["win", "item"])
    #expect(f.keyboardPid == nil)
}
