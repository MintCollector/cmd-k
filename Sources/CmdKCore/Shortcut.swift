import Foundation

/// The four modifier keys a shortcut can use. Caps Lock, Fn and numpad flags are never part of it.
public struct Modifiers: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = Modifiers(rawValue: 1 << 0)
    public static let shift = Modifiers(rawValue: 1 << 1)
    public static let option = Modifiers(rawValue: 1 << 2)
    public static let control = Modifiers(rawValue: 1 << 3)

    /// Builds modifiers from raw `CGEventFlags` bits, ignoring every bit but the four modifiers.
    public init(rawCGFlags flags: UInt64) {
        var m: Modifiers = []
        if flags & 0x100000 != 0 { m.insert(.command) }
        if flags & 0x20000 != 0 { m.insert(.shift) }
        if flags & 0x80000 != 0 { m.insert(.option) }
        if flags & 0x40000 != 0 { m.insert(.control) }
        self = m
    }

    static let names: [(Modifiers, String)] = [(.control, "control"), (.option, "option"), (.shift, "shift"), (.command, "command")]
}

extension Modifiers: Codable {
    public init(from decoder: Decoder) throws {
        let list = try decoder.singleValueContainer().decode([String].self)
        var m: Modifiers = []
        for name in list {
            guard let match = Modifiers.names.first(where: { $0.1 == name.lowercased() }) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown modifier \(name)"))
            }
            m.insert(match.0)
        }
        self = m
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(Modifiers.names.filter { contains($0.0) }.map(\.1))
    }
}

public struct Shortcut: Codable, Hashable, Sendable {
    public var keyCode: UInt16
    public var modifiers: Modifiers

    public init(keyCode: UInt16, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static let cmdK = Shortcut(keyCode: 40, modifiers: .command)

    /// Mac menu style: ⌃⌥⇧⌘ then the key.
    public var display: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + KeyNames.name(for: keyCode)
    }
}

/// Key codes for the US ANSI layout.
public enum KeyNames {
    static let characters: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9,
        "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
        "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26,
        "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35,
        "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42, ",": 43, "/": 44,
        "n": 45, "m": 46, ".": 47, "`": 50,
    ]

    static let specials: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 117: "⌦",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]

    static let namesByCode: [UInt16: String] = {
        var d = specials
        for (ch, code) in characters { d[code] = ch.uppercased() }
        return d
    }()

    public static func name(for keyCode: UInt16) -> String {
        namesByCode[keyCode] ?? "Key \(keyCode)"
    }

    public static func keyCode(forCharacter character: String) -> UInt16? {
        characters[character.lowercased()]
    }
}
