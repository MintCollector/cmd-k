import Foundation

/// What ⌘K does in one app.
public enum Entry: Hashable, Sendable {
    case menuPath([String])
    case shortcut(Shortcut)
    case passThrough
}

extension Entry: Codable {
    private enum Key: String, CodingKey { case menuPath, shortcut }

    public init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(), let word = try? single.decode(String.self) {
            guard word == "passThrough" else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown entry \"\(word)\""))
            }
            self = .passThrough
            return
        }
        let c = try decoder.container(keyedBy: Key.self)
        if let path = try c.decodeIfPresent([String].self, forKey: .menuPath) {
            self = .menuPath(path)
        } else if let s = try c.decodeIfPresent(Shortcut.self, forKey: .shortcut) {
            self = .shortcut(s)
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Entry needs menuPath, shortcut or \"passThrough\""))
        }
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .passThrough:
            var c = encoder.singleValueContainer()
            try c.encode("passThrough")
        case .menuPath(let p):
            var c = encoder.container(keyedBy: Key.self)
            try c.encode(p, forKey: .menuPath)
        case .shortcut(let s):
            var c = encoder.container(keyedBy: Key.self)
            try c.encode(s, forKey: .shortcut)
        }
    }
}

/// One layer 3 pattern: a case-insensitive regex matched against menu item titles.
public struct Pattern: Codable, Hashable, Sendable {
    public var regex: String
    public var enabled: Bool

    public init(regex: String, enabled: Bool = true) {
        self.regex = regex
        self.enabled = enabled
    }

    private enum CodingKeys: String, CodingKey { case regex, enabled }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        regex = try c.decode(String.self, forKey: .regex)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
    }

    /// nil when the regex compiles.
    public var validationError: String? {
        do {
            _ = try NSRegularExpression(pattern: regex, options: .caseInsensitive)
            return nil
        } catch {
            return "Invalid pattern: \(regex)"
        }
    }

    /// True when the regex is empty or only spaces: it never picks a palette.
    public var isBlank: Bool { regex.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Easy: case is ignored. Off: plain regex, so case matters (`(?i)` turns it off again).
    /// Either way it matches anywhere in the title unless it uses `^` or `$`.
    /// Throws the regex engine's error when the regex is invalid.
    public func makeRegex(easy: Bool) throws -> NSRegularExpression {
        try NSRegularExpression(pattern: regex, options: easy ? .caseInsensitive : [])
    }

    /// The regex whether or not the pattern is switched on; nil when blank or invalid.
    public func regex(easy: Bool) -> NSRegularExpression? {
        isBlank ? nil : try? makeRegex(easy: easy)
    }

    /// The regex used for picking: nil when switched off, blank or invalid.
    public func compiled(easy: Bool = true) -> NSRegularExpression? {
        enabled ? regex(easy: easy) : nil
    }
}

/// The user's changes only, as stored in config.json.
public struct UserConfig: Codable, Equatable, Sendable {
    public var trigger: Shortcut?
    public var entries: [String: Entry]
    public var patterns: [Pattern]?
    public var showFallThroughToast: Bool?
    /// nil means on: ignore case and match anywhere in the title.
    public var easyMatching: Bool?

    public init(trigger: Shortcut? = nil, entries: [String: Entry] = [:], patterns: [Pattern]? = nil,
                showFallThroughToast: Bool? = nil, easyMatching: Bool? = nil) {
        self.trigger = trigger
        self.entries = entries
        self.patterns = patterns
        self.showFallThroughToast = showFallThroughToast
        self.easyMatching = easyMatching
    }

    private enum CodingKeys: String, CodingKey { case trigger, entries, patterns, showFallThroughToast, easyMatching }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        trigger = try c.decodeIfPresent(Shortcut.self, forKey: .trigger)
        entries = try c.decodeIfPresent([String: Entry].self, forKey: .entries) ?? [:]
        patterns = try c.decodeIfPresent([Pattern].self, forKey: .patterns)
        showFallThroughToast = try c.decodeIfPresent(Bool.self, forKey: .showFallThroughToast)
        easyMatching = try c.decodeIfPresent(Bool.self, forKey: .easyMatching)
    }
}

public struct ResolvedEntry: Equatable, Sendable {
    public var entry: Entry
    public var builtIn: Bool

    public init(entry: Entry, builtIn: Bool) {
        self.entry = entry
        self.builtIn = builtIn
    }
}

/// Built-ins merged with the user's changes.
public struct EffectiveConfig: Equatable, Sendable {
    public var trigger: Shortcut
    public var entries: [String: ResolvedEntry]
    public var patterns: [Pattern]
    public var showFallThroughToast: Bool
    public var easyMatching: Bool

    public init(trigger: Shortcut, entries: [String: ResolvedEntry], patterns: [Pattern], showFallThroughToast: Bool = true,
                easyMatching: Bool = true) {
        self.trigger = trigger
        self.entries = entries
        self.patterns = patterns
        self.showFallThroughToast = showFallThroughToast
        self.easyMatching = easyMatching
    }
}
