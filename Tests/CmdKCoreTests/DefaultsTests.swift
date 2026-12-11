import Foundation
import Testing
@testable import CmdKCore

// Built-ins checked against the menus of real installed apps (2026-12-03).
@Test func appsWithAPaletteMenuItemUseIt() {
    #expect(Defaults.entries["com.microsoft.VSCode"] == .menuPath(["View", "Command Palette…"]))
    #expect(Defaults.entries["dev.zed.Zed"] == .menuPath(["Go", "Command Palette..."]))
    #expect(Defaults.entries["app.codeedit.CodeEdit"] == .menuPath(["View", "Show Command Palette"]))
    #expect(Defaults.entries["com.cmuxterm.app"] == .menuPath(["File", "Command Palette…"]))
    #expect(Defaults.entries["com.figma.Desktop"] == .menuPath(["Figma", "Actions…"]))
    #expect(Defaults.entries["com.automattic.beeper.desktop"] == .menuPath(["Beeper", "Command Bar…"]))
}

@Test func discordKeepsItsQuickSwitcher() {
    #expect(Defaults.entries["com.hnc.Discord"] == .passThrough)
}

@Test func commandBarPatternFindsBeeperStyleMenus() {
    guard case .found(let m) = PatternMatcher.best(in: tree(["Beeper", "Command Bar…"], ["Beeper", "Search…"]), patterns: Defaults.patterns)
    else { Issue.record("nothing found"); return }
    #expect(m.item.path == ["Beeper", "Command Bar…"])
    #expect(m.patternIndex == 1)
}

@Test func teamsOpensSearch() {
    #expect(Defaults.entries["com.microsoft.teams2"] == .shortcut(Shortcut(keyCode: 14, modifiers: .command)))
}

@Test func browsersSendCmdL() {
    let cmdL = Entry.shortcut(Shortcut(keyCode: 37, modifiers: .command))
    for id in ["com.apple.Safari", "com.google.Chrome", "company.thebrowser.Browser", "org.mozilla.firefox",
               "com.microsoft.edgemac", "com.brave.Browser", "net.imput.helium", "com.ardia.browser"] {
        #expect(Defaults.entries[id] == cmdL, "\(id)")
    }
}
