import Testing
@testable import CmdKCore

@Test func triggerCallsDecideOnce() {
    let g = TriggerGate(trigger: .cmdK); var calls = 0
    #expect(g.handle(down(40, .command)) { calls += 1; return true })
    #expect(g.handle(down(40, .command, repeat: true)) { calls += 1; return true })
    #expect(g.handle(up(40, .command)) { calls += 1; return true })
    #expect(calls == 1)
}

@Test func keyUpAfterCommandReleasedStillSwallowed() {
    let g = TriggerGate(trigger: .cmdK)
    #expect(g.handle(down(40, .command)) { true })
    #expect(g.handle(up(40, [])) { Issue.record(); return true })
}

@Test func passedTriggerPassesItsRepeatsAndKeyUp() {
    let g = TriggerGate(trigger: .cmdK)
    #expect(!g.handle(down(40, .command)) { false })
    #expect(!g.handle(down(40, .command, repeat: true)) { Issue.record(); return true })
    #expect(!g.handle(up(40, .command)) { Issue.record(); return true })
}

@Test func otherKeysAndModifierSetsPass() {
    let g = TriggerGate(trigger: .cmdK)
    #expect(!g.handle(down(40, [.command, .shift])) { Issue.record(); return true })
    #expect(!g.handle(down(40, [])) { Issue.record(); return true })
    #expect(!g.handle(down(41, .command)) { Issue.record(); return true })
}

@Test func ourOwnPostsAreIgnored() {
    let g = TriggerGate(trigger: .cmdK)
    #expect(!g.handle(down(40, .command, ours: true)) { Issue.record(); return true })
}

@Test func secondPressDecidesAgain() {
    let g = TriggerGate(trigger: .cmdK); var calls = 0
    _ = g.handle(down(40, .command)) { calls += 1; return true }
    _ = g.handle(up(40, .command)) { true }
    _ = g.handle(down(40, .command)) { calls += 1; return true }
    #expect(calls == 2)
}
