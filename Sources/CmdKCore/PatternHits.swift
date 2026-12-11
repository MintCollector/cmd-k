import Foundation

/// What a pattern's hit means in its app.
public enum HitMark: Equatable, Sendable {
    /// This pattern wins in this app, on this item.
    case picks
    /// An earlier pattern (1-based number) wins in this app.
    case beatenBy(Int)
    /// This pattern hits `count` (2 or more) items in this app, so it picks none of them.
    case ambiguous(count: Int)
    /// The app has a rule (saved or pass-through), so patterns don't apply.
    case ownRule
    /// The pattern is switched off.
    case off
    /// The pattern is blank: every item is listed so you can see what exists.
    case browsing
}

public struct PatternHit: Equatable, Sendable {
    public var item: MenuItem
    public var mark: HitMark
}

public struct AppHits: Equatable, Sendable {
    public var bundleID: String
    public var name: String
    public var hits: [PatternHit]
}

/// Everything one pattern hits across the cached apps.
public struct HitReport: Equatable, Sendable {
    public var apps: [AppHits] = []
    public var hitCount = 0
    public var picksCount = 0
    public var ambiguousCount = 0
    /// The regex engine's message when the pattern doesn't compile.
    public var error: String?
}

extension PatternMatcher {
    /// What pattern `index` hits in each app, and what each hit means there. Apps with no hits are left out.
    public static func hits(of index: Int, patterns: [Pattern], easy: Bool,
                            entries: [CacheEntry], hasRule: (String) -> Bool) -> HitReport {
        var report = HitReport()
        guard patterns.indices.contains(index) else { return report }
        let pattern = patterns[index]

        var regex: NSRegularExpression?
        if !pattern.isBlank {
            do { regex = try pattern.makeRegex(easy: easy) } catch {
                report.error = (error as NSError).localizedDescription
                return report
            }
        }

        for e in entries {
            let items = regex.map { leafHits($0, in: e.tree) } ?? candidates(e.tree)
            guard !items.isEmpty else { continue }
            var winner: Int?
            if regex != nil, pattern.enabled, !hasRule(e.bundleID), case .found(let m) = best(in: e.tree, patterns: patterns, easy: easy) {
                winner = m.patternIndex
            }
            report.add(e, items, mark: mark(index: index, pattern: pattern, ruled: hasRule(e.bundleID), winner: winner, count: items.count))
        }
        return report
    }

    /// Every pattern's report at once. Each regex runs once per app and the winner comes from those
    /// same hits, so the cost grows with patterns × items (not patterns² × items, as calling
    /// `hits(of:)` per row would). Stops early, returning what it has, when its task is cancelled.
    public static func allHits(patterns: [Pattern], easy: Bool, entries: [CacheEntry],
                               hasRule: (String) -> Bool) -> [HitReport] {
        var reports = [HitReport](repeating: HitReport(), count: patterns.count)
        var regexes: [NSRegularExpression?] = []
        for (i, p) in patterns.enumerated() {
            if p.isBlank { regexes.append(nil); continue }
            do { regexes.append(try p.makeRegex(easy: easy)) } catch {
                regexes.append(nil)
                reports[i].error = (error as NSError).localizedDescription
            }
        }
        for e in entries {
            if Task.isCancelled { break }
            let leaves = candidates(e.tree)
            // Normalize each title once, not once per pattern.
            let titles = leaves.map { normalize($0.title) as NSString }
            let hits = regexes.map { r in
                r.map { r in
                    zip(leaves, titles).filter { r.firstMatch(in: $1 as String, range: NSRange(location: 0, length: $1.length)) != nil }
                        .map(\.0)
                }
            }
            let ruled = hasRule(e.bundleID)
            let winner = patterns.indices.first { patterns[$0].enabled && hits[$0]?.count == 1 }
            for (i, p) in patterns.enumerated() where reports[i].error == nil {
                let items = p.isBlank ? leaves : hits[i] ?? []
                guard !items.isEmpty else { continue }
                reports[i].add(e, items, mark: mark(index: i, pattern: p, ruled: ruled, winner: winner, count: items.count))
            }
        }
        return reports
    }

    /// What pattern `index`'s hits mean in one app. `winner` is the index `best` picks there, if any.
    static func mark(index: Int, pattern: Pattern, ruled: Bool, winner: Int?, count: Int) -> HitMark {
        if pattern.isBlank { return .browsing }
        if ruled { return .ownRule }
        if !pattern.enabled { return .off }
        if let w = winner, w < index { return .beatenBy(w + 1) }
        if count > 1 { return .ambiguous(count: count) }
        return .picks
    }
}

extension HitReport {
    mutating func add(_ e: CacheEntry, _ items: [MenuItem], mark: HitMark) {
        apps.append(AppHits(bundleID: e.bundleID, name: e.name ?? e.bundleID, hits: items.map { PatternHit(item: $0, mark: mark) }))
        hitCount += items.count
        if mark == .picks { picksCount += 1 }
        if case .ambiguous = mark { ambiguousCount += 1 }
    }
}
