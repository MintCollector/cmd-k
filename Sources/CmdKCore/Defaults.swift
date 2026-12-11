import Foundation

/// Built-in entries and patterns. The user's config.json overrides them.
///
/// Prefer a menu path when the app lists its palette in a menu: CmdK then posts the item's own
/// shortcut, so a rebinding in the app is followed. Use a shortcut only for apps whose palette
/// isn't in any menu. Menu paths below were read from the apps' real menus on 2026-12-03.
public enum Defaults {
    static let shiftCmdP = Shortcut(keyCode: 35, modifiers: [.shift, .command])
    static let shiftCmdA = Shortcut(keyCode: 0, modifiers: [.shift, .command])
    static let cmdP = Shortcut(keyCode: 35, modifiers: .command)
    static let shiftCmdO = Shortcut(keyCode: 31, modifiers: [.shift, .command])
    static let cmdL = Shortcut(keyCode: 37, modifiers: .command)

    public static let entries: [String: Entry] = {
        var e: [String: Entry] = [:]

        // Palette listed in the app's menus.
        e["com.microsoft.VSCode"] = .menuPath(["View", "Command Palette…"])
        e["dev.zed.Zed"] = .menuPath(["Go", "Command Palette..."])
        e["app.codeedit.CodeEdit"] = .menuPath(["View", "Show Command Palette"])
        e["com.mitchellh.ghostty"] = .menuPath(["View", "Command Palette"])
        e["com.cmuxterm.app"] = .menuPath(["File", "Command Palette…"])
        e["com.anthropic.claudefordesktop"] = .menuPath(["View", "Command Palette…"])
        e["com.figma.Desktop"] = .menuPath(["Figma", "Actions…"])
        e["com.automattic.beeper.desktop"] = .menuPath(["Beeper", "Command Bar…"])

        // Palette not in any menu (or not checked on a real install): post its shortcut.
        for id in ["com.todesktop.230313mzl4w4u92", "com.sublimetext.4"] {  // Cursor, Sublime Text
            e[id] = .shortcut(shiftCmdP)
        }
        for id in ["com.jetbrains.intellij", "com.jetbrains.intellij.ce", "com.jetbrains.pycharm", "com.jetbrains.pycharm.ce",
                   "com.jetbrains.WebStorm", "com.jetbrains.goland", "com.jetbrains.rider", "com.jetbrains.CLion",
                   "com.jetbrains.rubymine", "com.jetbrains.PhpStorm", "com.jetbrains.datagrip", "com.google.android.studio"] {
            e[id] = .shortcut(shiftCmdA)  // Find Action
        }
        e["md.obsidian"] = .shortcut(cmdP)
        e["com.apple.dt.Xcode"] = .shortcut(shiftCmdO)  // Open Quickly
        // Teams has no palette; its search box (people, chats, channels) is the closest thing.
        e["com.microsoft.teams2"] = .shortcut(Shortcut(keyCode: 14, modifiers: .command))  // ⌘E

        // ⌘K is already the palette and isn't in any menu, so the key itself is the only way in.
        for id in ["com.tinyspeck.slackmacgap", "com.superhuman.electron", "com.akiflow.akiflow",
                   "com.hnc.Discord", "com.linear", "com.raycast.macos"] {
            e[id] = .passThrough
        }

        // Browsers: ⌘L, the address bar (Arc's and Ardia's Command Bar). Closest thing to a palette.
        for id in ["com.apple.Safari", "com.google.Chrome", "company.thebrowser.Browser", "org.mozilla.firefox",
                   "com.microsoft.edgemac", "com.brave.Browser", "net.imput.helium", "com.ardia.browser"] {
            e[id] = .shortcut(cmdL)
        }
        return e
    }()

    /// Layer 3, most specific first.
    public static let patterns: [Pattern] = [
        #"command\s*palette"#,
        #"command\s*bar"#,
        #"show\s+all\s+commands"#,
        #"all\s+commands"#,
        #"open\s+quickly"#,
        #"find\s+action"#,
        #"go\s+to\s+anything"#,
        #"quick\s+open"#,
    ].map { Pattern(regex: $0) }
}
