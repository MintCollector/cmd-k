import Testing
@testable import CmdKCore

@Test func savedShortcutPosts() {
    let d = Resolver.decide(bundleID: "com.sublimetext.4", config: cfg(), cache: nil)
    #expect(d == Decision(action: .post(Shortcut(keyCode: 35, modifiers: [.shift, .command])), layer: .saved(builtIn: true), brokenSavedPath: nil))
    #expect(d.swallows)
}

@Test func passThroughLetsKeyThroughWithDefaultTrigger() {
    let d = Resolver.decide(bundleID: "com.tinyspeck.slackmacgap", config: cfg(), cache: nil)
    #expect(d.action == .letThrough && d.layer == .passThrough(builtIn: true) && !d.swallows)
}

@Test func passThroughPostsCmdKWhenTriggerChanged() {
    let c = cfg(trigger: Shortcut(keyCode: 49, modifiers: .option))
    #expect(Resolver.decide(bundleID: "com.tinyspeck.slackmacgap", config: c, cache: nil).action == .post(.cmdK))
}

@Test func brokenSavedPathFallsToPattern() {
    let c = cfg(user: ["x.app": .menuPath(["View", "Gone"])])
    let cache = cacheEntry("x.app", paths: [["View", "Command Palette"]], patterns: Defaults.patterns)
    let d = Resolver.decide(bundleID: "x.app", config: c, cache: cache)
    #expect(d.action == .runMenuPath(["View", "Command Palette"]))
    #expect(d.brokenSavedPath == ["View", "Gone"])
    guard case .pattern(let m) = d.layer else { Issue.record("not layer 3"); return }
    #expect(m.patternIndex == 0)
}

@Test func savedPathPresentInCacheRuns() {
    let c = cfg(user: ["x.app": .menuPath(["View", "Palette"])])
    let cache = cacheEntry("x.app", paths: [["View", "Palette"]], patterns: Defaults.patterns)
    let d = Resolver.decide(bundleID: "x.app", config: c, cache: cache)
    #expect(d == Decision(action: .runMenuPath(["View", "Palette"]), layer: .saved(builtIn: false), brokenSavedPath: nil))
}

@Test func savedPathTrustedBeforeMenusRead() {
    let c = cfg(user: ["x.app": .menuPath(["View", "Palette"])])
    #expect(Resolver.decide(bundleID: "x.app", config: c, cache: nil).action == .runMenuPath(["View", "Palette"]))
}

@Test func unknownAppNothingFoundLetsThrough() {
    let cache = cacheEntry("com.apple.Terminal", paths: [["Edit", "Clear to Start"]], patterns: Defaults.patterns)
    let d = Resolver.decide(bundleID: "com.apple.Terminal", config: cfg(), cache: cache)
    #expect(d.action == .letThrough && d.layer == .nothingFound)
}

@Test func unknownAppNotReadYetLetsThrough() {
    let d = Resolver.decide(bundleID: "new.app", config: cfg(), cache: nil)
    #expect(d.layer == .notReadYet && d.action == .letThrough)
}

@Test func noFrontAppLetsThrough() {
    #expect(Resolver.decide(bundleID: nil, config: cfg(), cache: nil) == Decision(action: .letThrough, layer: .noFrontApp, brokenSavedPath: nil))
}
