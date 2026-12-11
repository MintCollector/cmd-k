import Foundation

/// A readable, greppable text version of one app's menus, for writing rules.
public enum MenuText {
    public static func render(_ e: CacheEntry, patterns: [Pattern], easy: Bool = true) -> String {
        var out = "\(e.name ?? e.bundleID) (\(e.bundleID)) version \(e.version) · \(e.itemCount) items"
        if let readAt = e.readAt { out += " · read \(ISO8601DateFormatter().string(from: readAt))" }
        out += "\n"
        switch e.lookup {
        case .found(let m):
            out += "Palette: \(m.item.path.joined(separator: " › ")) (pattern #\(m.patternIndex + 1))\n"
        case .nothingFound:
            out += "Palette: none found\n"
        }
        out += "\n"
        let hits = PatternMatcher.firstMatchingPattern(by: e.tree, patterns: patterns, easy: easy)
        var winner: [String]?
        if case .found(let m) = e.lookup { winner = m.item.path }
        for item in e.tree.flattened() {
            var line = String(repeating: "  ", count: item.path.count) + item.title
            if let s = item.shortcut { line += "  \(s.display)" }
            if !item.enabled { line += "  (disabled)" }
            if let n = hits[item.path] { line += "  [#\(n + 1)]" }
            if item.path == winner { line += "  ★" }
            out += line + "\n"
        }
        return out
    }

    public static func fileName(name: String, bundleID: String) -> String {
        let safe = name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        return "\(safe) [\(bundleID)].txt"
    }
}
