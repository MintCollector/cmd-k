import Foundation
import Testing
@testable import CmdKCore

extension InspectorReading {
    static func sample(front name: String, pid: Int32) -> InspectorReading {
        InspectorReading(frontApp: AppIdentity(pid: pid, bundleID: "com.example.\(name)", version: "1", name: name),
                         readAt: Date(timeIntervalSince1970: 0))
    }
}

@Test func summarySaysWhereTheTriggerGoes() {
    var r = InspectorReading.sample(front: "VS Code", pid: 3)
    r.decision = Decision(action: .runMenuPath(["View", "Command Palette…"]), layer: .saved(builtIn: true))
    r.facts = LiveFacts(keyboardPid: 9, hasWindow: true, item: .enabled); r.keyboardPid = 9; r.keyboardName = "Floe"
    #expect(r.keyboardElsewhere)
    #expect(r.summary(config: cfg()) == "Goes on to Floe: the keyboard isn't in VS Code")
    r.facts.keyboardPid = 3; r.keyboardPid = 3
    #expect(!r.keyboardElsewhere)
    #expect(r.summary(config: cfg()) == "Opens Command Palette")
}

@Test func summaryForPassThroughAndShortcut() {
    var r = InspectorReading.sample(front: "Slack", pid: 4)
    r.decision = Decision(action: .letThrough, layer: .passThrough(builtIn: true))
    #expect(r.summary(config: cfg()) == "Goes to Slack as usual")
    r.decision = Decision(action: .post(Shortcut(keyCode: 37, modifiers: .command)), layer: .saved(builtIn: true))
    #expect(r.summary(config: cfg()) == "Sends ⌘L")
}

@Test func summaryWithNoApp() {
    #expect(InspectorReading(readAt: Date()).summary(config: cfg()) == "No app to act on")
}

@Test func targetIsLastOtherAppWhenCmdKInFront() {
    let a = AppIdentity(pid: 3, bundleID: "a", version: "", name: "A")
    let b = AppIdentity(pid: 5, bundleID: "b", version: "", name: "B")
    #expect(InspectorTarget.pick(front: nil, last: a, lastAlive: true) == a)
    #expect(InspectorTarget.pick(front: nil, last: a, lastAlive: false) == nil)
    #expect(InspectorTarget.pick(front: b, last: a, lastAlive: true) == b)
}

// Final review: while CmdK's own Settings has the keyboard, judge the target app as if it had it.
@Test func ownKeyboardIsJudgedAsTheTargets() {
    let (facts, own) = InspectorReading.judge(LiveFacts(keyboardPid: 50, hasWindow: true), target: 7, ownPid: 50)
    #expect(own)
    #expect(facts.keyboardPid == 7)
    let (other, notOwn) = InspectorReading.judge(LiveFacts(keyboardPid: 9), target: 7, ownPid: 50)
    #expect(!notOwn)
    #expect(other.keyboardPid == 9)
}

@Test func ownKeyboardShowsNoWarning() {
    let app = AppIdentity(pid: 7, bundleID: "com.microsoft.VSCode", version: "1", name: "Code")
    let r = InspectorReading(frontApp: app, keyboardPid: 50, keyboardName: "CmdK",
                             facts: LiveFacts(keyboardPid: 7, hasWindow: true, item: .enabled),
                             decision: Decision(action: .runMenuPath(["View", "Command Palette"]), layer: .pattern(PatternMatch(patternIndex: 0, item: MenuItem(title: "Command Palette", path: ["View", "Command Palette"], shortcut: nil, enabled: true, children: [])))),
                             ownKeyboard: true, readAt: Date())
    #expect(!r.keyboardElsewhere)
    #expect(r.verdict == .run)
}
