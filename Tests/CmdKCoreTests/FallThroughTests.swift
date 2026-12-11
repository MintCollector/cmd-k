import Foundation
import Testing
@testable import CmdKCore

@Test func fallThroughNoticeOnlyForUnplannedPassThrough() {
    #expect(Decision(action: .letThrough, layer: .nothingFound).notifiesFallThrough)
    #expect(Decision(action: .letThrough, layer: .notReadYet).notifiesFallThrough)
    #expect(!Decision(action: .letThrough, layer: .passThrough(builtIn: true)).notifiesFallThrough)
    #expect(!Decision(action: .letThrough, layer: .noFrontApp).notifiesFallThrough)
    #expect(!Decision(action: .post(.cmdK), layer: .saved(builtIn: false)).notifiesFallThrough)
}

@Test func keyHandlerReportsFallThrough() {
    var notices: [String] = []
    let cache = MenuCache(reader: FakeReader(error: AXTimeout()), patterns: Defaults.patterns, fileURL: nil)
    let h = KeyHandler(cache: cache, config: cfg(), run: { _, _, _ in },
                       fellThrough: { _, bundleID in notices.append(bundleID) })
    h.setFrontApp(pid: 3, bundleID: "com.apple.Terminal")
    #expect(!h.handle(down(40, .command)))
    _ = h.handle(up(40, .command))
    h.setFrontApp(pid: 4, bundleID: "com.tinyspeck.slackmacgap")
    #expect(!h.handle(down(40, .command)))
    #expect(notices == ["com.apple.Terminal"])
}

@Test func claudeUsesItsMenuItem() {
    #expect(Defaults.entries["com.anthropic.claudefordesktop"] == .menuPath(["View", "Command Palette…"]))
}

@Test func toastSettingDefaultsOnAndRoundTrips() throws {
    #expect(ConfigStore.effective(from: UserConfig()).showFallThroughToast)
    let user = try JSONDecoder().decode(UserConfig.self, from: Data(#"{"showFallThroughToast":false}"#.utf8))
    #expect(!ConfigStore.effective(from: user).showFallThroughToast)
}
