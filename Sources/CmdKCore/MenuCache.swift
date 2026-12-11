import Foundation
import os

/// What we know about one app's menus.
public struct CacheEntry: Codable, Equatable, Sendable {
    public var bundleID: String
    public var version: String
    public var tree: [MenuItem]
    public var itemCount: Int
    public var readMilliseconds: Double
    public var lookup: PaletteLookup
    /// When the menus were read. Optional so older cache files still load.
    public var readAt: Date?
    /// The app's name when read, so apps that aren't running can still be listed by name.
    public var name: String?

    public init(bundleID: String, version: String, tree: [MenuItem], itemCount: Int, readMilliseconds: Double,
                lookup: PaletteLookup, readAt: Date? = nil, name: String? = nil) {
        self.bundleID = bundleID
        self.version = version
        self.tree = tree
        self.itemCount = itemCount
        self.readMilliseconds = readMilliseconds
        self.lookup = lookup
        self.readAt = readAt
        self.name = name
    }
}

public struct AppIdentity: Hashable, Sendable {
    public var pid: Int32
    public var bundleID: String
    public var version: String
    public var name: String

    public init(pid: Int32, bundleID: String, version: String, name: String) {
        self.pid = pid
        self.bundleID = bundleID
        self.version = version
        self.name = name
    }
}

/// Reads one app's menu bar. The real one uses Accessibility; tests use a fake.
public protocol MenuReading: Sendable {
    func readTree(pid: Int32) throws -> [MenuItem]
}

/// Menu trees and layer 3 results per app. `entry(for:)` is safe to call from the event tap.
public final class MenuCache: @unchecked Sendable {
    private struct State {
        var entries: [String: CacheEntry] = [:]
        var errors: [String: String] = [:]
        var inFlight: Set<String> = []
        var patterns: [Pattern]
        var easy: Bool
    }

    private let reader: MenuReading
    private let fileURL: URL?
    private let state: OSAllocatedUnfairLock<State>
    private let queue = DispatchQueue(label: "cmdk.menu-cache", qos: .userInitiated, attributes: .concurrent)
    private let saveQueue = DispatchQueue(label: "cmdk.menu-cache.save", qos: .utility)
    private let now: @Sendable () -> Date
    private let textDirectory: URL?


    /// `textDirectory`: when given, a readable text file per app (see `MenuText`) is kept there.
    public init(reader: MenuReading, patterns: [Pattern], easy: Bool = true, fileURL: URL?, textDirectory: URL? = nil,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.reader = reader
        self.fileURL = fileURL
        self.textDirectory = textDirectory
        self.now = now
        var initial = State(patterns: patterns, easy: easy)
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([String: CacheEntry].self, from: data) {
            // Lookups on disk may come from older patterns: recompute them with the current ones.
            initial.entries = saved.mapValues { e in
                var e = e
                e.lookup = PatternMatcher.best(in: e.tree, patterns: patterns, easy: easy)
                return e
            }
        }
        state = OSAllocatedUnfairLock(initialState: initial)
    }

    /// Waits for pending writes of the cache file.
    public func flush() { saveQueue.sync {} }

    public static var defaultURL: URL {
        ConfigStore.defaultURL.deletingLastPathComponent().appendingPathComponent("menu-cache.json")
    }

    public static var defaultTextDirectory: URL {
        ConfigStore.defaultURL.deletingLastPathComponent().appendingPathComponent("menus", isDirectory: true)
    }

    /// Names entries saved before names were kept.
    public func fillMissingNames(_ name: (String) -> String) {
        let missing = state.withLock { s in s.entries.values.filter { $0.name == nil }.map(\.bundleID) }
        let names = Dictionary(uniqueKeysWithValues: missing.map { ($0, name($0)) })
        state.withLock { s in for (id, n) in names { s.entries[id]?.name = n } }
    }

    /// Rewrites every app's text file (e.g. at startup, for menus read by an older build).
    public func writeAllText() { persist(textFor: nil) }

    /// Every app whose menus have been read, running or not.
    public func allEntries() -> [CacheEntry] {
        state.withLock { Array($0.entries.values) }
            .sorted { (($0.name ?? $0.bundleID).lowercased(), $0.bundleID) < (($1.name ?? $1.bundleID).lowercased(), $1.bundleID) }
    }

    public func entry(for bundleID: String) -> CacheEntry? {
        state.withLock { $0.entries[bundleID] }
    }

    public func lastError(for bundleID: String) -> String? {
        state.withLock { $0.errors[bundleID] }
    }

    /// `retryAfter`: when given, a read that finds no palette is tried once more after this pause
    /// (an app may still be building its menu bar just after it comes to the front).
    public func refreshIfStale(_ app: AppIdentity, retryAfter: Duration? = nil) async {
        // A found palette is locked in: only `forceRefresh` (Read Menus Again) replaces it.
        // No palette yet: read on every refresh; the app may not have built its menus last time.
        let fresh = state.withLock { s -> Bool in
            guard let e = s.entries[app.bundleID] else { return false }
            return e.lookup != .nothingFound
        }
        guard !fresh else { return }
        await read(app)
        if let retryAfter, entry(for: app.bundleID)?.lookup == .nothingFound {
            try? await Task.sleep(for: retryAfter)
            await read(app)
        }
    }

    public func forceRefresh(_ app: AppIdentity) async {
        await read(app)
    }

    /// Recomputes every stored lookup from stored trees. Never reads menus.
    public func setPatterns(_ patterns: [Pattern], easy: Bool = true) {
        state.withLock { s in
            s.patterns = patterns
            s.easy = easy
            for id in s.entries.keys {
                s.entries[id]!.lookup = PatternMatcher.best(in: s.entries[id]!.tree, patterns: patterns, easy: easy)
            }
        }
        persist(textFor: nil)
    }

    private func read(_ app: AppIdentity) async {
        let claimed = state.withLock { s -> Bool in
            if s.inFlight.contains(app.bundleID) { return false }
            s.inFlight.insert(app.bundleID)
            return true
        }
        guard claimed else { return }

        let outcome: Result<([MenuItem], Double), Error> = await withCheckedContinuation { cont in
            queue.async { [reader] in
                let start = DispatchTime.now().uptimeNanoseconds
                let result = Result { try reader.readTree(pid: app.pid) }
                let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                cont.resume(returning: result.map { ($0, ms) })
            }
        }

        // Heavy work happens outside the lock, so the event tap's entry(for:) never waits on it.
        let (patterns, easy) = state.withLock { ($0.patterns, $0.easy) }
        let built: CacheEntry? = (try? outcome.get()).map { tree, ms in
            CacheEntry(bundleID: app.bundleID, version: app.version, tree: tree,
                       itemCount: tree.flattened().count, readMilliseconds: ms,
                       lookup: PatternMatcher.best(in: tree, patterns: patterns, easy: easy), readAt: now(), name: app.name)
        }
        state.withLock { s in
            s.inFlight.remove(app.bundleID)
            switch outcome {
            case .success:
                var entry = built!
                if s.patterns != patterns || s.easy != easy {
                    entry.lookup = PatternMatcher.best(in: entry.tree, patterns: s.patterns, easy: s.easy)
                }
                s.entries[app.bundleID] = entry
                s.errors[app.bundleID] = nil
            case .failure(let error):
                s.errors[app.bundleID] = "Couldn't read menus: \(error)"
            }
        }
        if case .success = outcome { persist(textFor: [app.bundleID]) }
    }

    /// Writes the cache file in the background. The snapshot is taken on the save queue, so the
    /// last write is always the newest state.
    /// `textFor`: the apps whose text files to rewrite; nil means all of them (patterns changed).
    private func persist(textFor ids: [String]?) {
        saveQueue.async { [state, fileURL, textDirectory] in
            let (snapshot, patterns, easy) = state.withLock { ($0.entries, $0.patterns, $0.easy) }
            if let fileURL {
                try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? JSONEncoder().encode(snapshot).write(to: fileURL, options: .atomic)
            }
            if let textDirectory {
                try? FileManager.default.createDirectory(at: textDirectory, withIntermediateDirectories: true)
                let existing = (try? FileManager.default.contentsOfDirectory(atPath: textDirectory.path)) ?? []
                for id in ids ?? Array(snapshot.keys) {
                    guard let e = snapshot[id] else { continue }
                    let name = MenuText.fileName(name: e.name ?? e.bundleID, bundleID: e.bundleID)
                    // Drop an older file for the same app under another name.
                    for old in existing where old.hasSuffix("[\(id)].txt") && old != name {
                        try? FileManager.default.removeItem(at: textDirectory.appendingPathComponent(old))
                    }
                    let file = textDirectory.appendingPathComponent(name)
                    try? MenuText.render(e, patterns: patterns, easy: easy).write(to: file, atomically: true, encoding: .utf8)
                }
            }
        }
    }
}
