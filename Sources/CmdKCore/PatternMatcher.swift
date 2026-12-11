import Foundation

public struct PatternMatch: Codable, Hashable, Sendable {
    /// 0-based; the UI shows it as #index+1.
    public var patternIndex: Int
    public var item: MenuItem

    public init(patternIndex: Int, item: MenuItem) {
        self.patternIndex = patternIndex
        self.item = item
    }
}

public enum PaletteLookup: Codable, Hashable, Sendable {
    case found(PatternMatch)
    case nothingFound
}

/// Layer 3: finds an app's palette item with the ordered pattern list.
public enum PatternMatcher {
    /// Removes a trailing "…" or "..." and surrounding spaces.
    public static func normalize(_ title: String) -> String {
        var t = title.trimmingCharacters(in: .whitespaces)
        if t.hasSuffix("…") { t.removeLast() } else if t.hasSuffix("...") { t.removeLast(3) }
        return t.trimmingCharacters(in: .whitespaces)
    }

    static func compiled(_ patterns: [Pattern], easy: Bool) -> [(index: Int, regex: NSRegularExpression)] {
        patterns.enumerated().compactMap { i, p in p.compiled(easy: easy).map { (i, $0) } }
    }

    static func matches(_ regex: NSRegularExpression, _ item: MenuItem) -> Bool {
        let title = normalize(item.title)
        return regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)) != nil
    }

    /// Leaf items only: submenus never match.
    static func candidates(_ tree: [MenuItem]) -> [MenuItem] {
        tree.flattened().filter { $0.children.isEmpty }
    }

    /// Leaves the regex matches, in menu order. Disabled items count.
    public static func leafHits(_ regex: NSRegularExpression, in tree: [MenuItem]) -> [MenuItem] {
        candidates(tree).filter { matches(regex, $0) }
    }

    /// The first pattern that hits exactly one item wins. A pattern hitting several items is
    /// ambiguous in this app, so it is skipped.
    public static func best(in tree: [MenuItem], patterns: [Pattern], easy: Bool = true) -> PaletteLookup {
        let items = candidates(tree)
        for (index, regex) in compiled(patterns, easy: easy) {
            let hits = items.filter { matches(regex, $0) }
            if hits.count == 1 { return .found(PatternMatch(patternIndex: index, item: hits[0])) }
        }
        return .nothingFound
    }

    /// Each matching item's path → the first pattern index it matches (for Flow highlighting); the
    /// winning item → the pattern that picked it.
    public static func firstMatchingPattern(by tree: [MenuItem], patterns: [Pattern], easy: Bool = true) -> [[String]: Int] {
        let regexes = compiled(patterns, easy: easy)
        var map: [[String]: Int] = [:]
        for item in candidates(tree) {
            if let hit = regexes.first(where: { matches($0.regex, item) }) { map[item.path] = hit.index }
        }
        // An earlier pattern may be ambiguous and skipped: the winner carries the pattern that picked it.
        if case .found(let m) = best(in: tree, patterns: patterns, easy: easy) { map[m.item.path] = m.patternIndex }
        return map
    }
}
