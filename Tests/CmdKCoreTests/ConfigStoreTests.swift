import Foundation
import Testing
@testable import CmdKCore

@Test func missingFileGivesDefaults() {
    let store = ConfigStore(fileURL: tmp("none.json")); store.load()
    #expect(store.effective.trigger == .cmdK)
    #expect(store.effective.patterns == Defaults.patterns)
    #expect(store.effective.entries["com.tinyspeck.slackmacgap"] == ResolvedEntry(entry: .passThrough, builtIn: true))
    #expect(store.loadError == nil)
}

@Test func userEntryOverridesBuiltIn() throws {
    let url = tmp("c.json")
    try write(#"{"entries":{"com.microsoft.VSCode":{"menuPath":["View","Command Palette…"]}}}"#, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    #expect(store.loadError == nil)
    #expect(store.effective.entries["com.microsoft.VSCode"] == ResolvedEntry(entry: .menuPath(["View", "Command Palette…"]), builtIn: false))
}

@Test func userPatternsReplaceDefaultsEntirely() throws {
    let url = tmp("c.json")
    try write(#"{"patterns":[{"regex":"quick\\s+open","enabled":true}]}"#, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    #expect(store.effective.patterns == [Pattern(regex: #"quick\s+open"#)])
}

@Test func brokenJSONFallsBackAndLeavesFileAlone() throws {
    let url = tmp("c.json"); let broken = "{ not json"
    try write(broken, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    #expect(store.loadError != nil)
    #expect(store.effective.patterns == Defaults.patterns)
    #expect(try String(contentsOf: url, encoding: .utf8) == broken)
}

@Test func saveRoundTrips() throws {
    let url = tmp("sub/c.json"); let store = ConfigStore(fileURL: url)
    let user = UserConfig(trigger: Shortcut(keyCode: 49, modifiers: .option), entries: ["a.b": .passThrough], patterns: nil, showFallThroughToast: false)
    try store.save(user)
    let again = ConfigStore(fileURL: url); again.load()
    #expect(again.user == user)
    #expect(again.effective.trigger == Shortcut(keyCode: 49, modifiers: .option))
}

@Test func entryJSONShapes() throws {
    let json = #"{"entries":{"a":"passThrough","b":{"shortcut":{"keyCode":35,"modifiers":["shift","command"]}},"c":{"menuPath":["View","X"]}}}"#
    let user = try JSONDecoder().decode(UserConfig.self, from: Data(json.utf8))
    #expect(user.entries["a"] == .passThrough)
    #expect(user.entries["b"] == .shortcut(Shortcut(keyCode: 35, modifiers: [.shift, .command])))
    #expect(user.entries["c"] == .menuPath(["View", "X"]))
    let back = try JSONDecoder().decode(UserConfig.self, from: JSONEncoder().encode(user))
    #expect(back == user)
}

@Test func invalidRegexReportsError() {
    #expect(Pattern(regex: "command(").validationError != nil)
    #expect(Pattern(regex: #"command\s*palette"#).validationError == nil)
}

@Test func defaultPatternsInOrder() {
    #expect(Defaults.patterns.map(\.regex) == [#"command\s*palette"#, #"command\s*bar"#, #"show\s+all\s+commands"#, #"all\s+commands"#, #"open\s+quickly"#, #"find\s+action"#, #"go\s+to\s+anything"#, #"quick\s+open"#])
}

@Test func easyMatchingIsOnByDefault() throws {
    #expect(ConfigStore.effective(from: UserConfig()).easyMatching == true)
    let url = tmp("c.json")
    try write(#"{"easyMatching":false}"#, to: url)
    let store = ConfigStore(fileURL: url); store.load()
    #expect(store.loadError == nil)
    #expect(store.effective.easyMatching == false)
}
