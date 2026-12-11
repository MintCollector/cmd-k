import Foundation
import Testing
@testable import CmdKCore

@Test func displayOrdersModifiersLikeMacMenus() {
    #expect(Shortcut(keyCode: 35, modifiers: [.command, .shift]).display == "⇧⌘P")
    #expect(Shortcut.cmdK.display == "⌘K")
    #expect(Shortcut(keyCode: 44, modifiers: .command).display == "⌘/")
    #expect(Shortcut(keyCode: 0, modifiers: [.control, .option, .shift, .command]).display == "⌃⌥⇧⌘A")
}

@Test func cgFlagsIgnoreCapsLockFnAndNumpad() {
    let flags: UInt64 = 0x100000 | 0x10000 | 0x800000 | 0x200000
    #expect(Modifiers(rawCGFlags: flags) == .command)
}

@Test func characterToKeyCode() {
    #expect(KeyNames.keyCode(forCharacter: "p") == 35)
    #expect(KeyNames.keyCode(forCharacter: "P") == 35)
    #expect(KeyNames.keyCode(forCharacter: "/") == 44)
    #expect(KeyNames.keyCode(forCharacter: "é") == nil)
}

@Test func shortcutJSONIsHandEditable() throws {
    let json = try String(decoding: JSONEncoder().encode(Shortcut(keyCode: 35, modifiers: [.shift, .command])), as: UTF8.self)
    #expect(json.contains("\"keyCode\":35"))
    #expect(json.contains("\"shift\"") && json.contains("\"command\""))
}

@Test func modifiersDecodeFromStringArray() throws {
    let s = try JSONDecoder().decode(Shortcut.self, from: Data(#"{"keyCode":40,"modifiers":["command"]}"#.utf8))
    #expect(s == .cmdK)
}
