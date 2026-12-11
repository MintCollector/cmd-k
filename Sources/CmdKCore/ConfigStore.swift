import Foundation

/// Loads and saves the user's config.json and merges it with the built-ins.
public final class ConfigStore {
    public let fileURL: URL
    public private(set) var user = UserConfig()
    public private(set) var loadError: String?

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CmdK/config.json")
    }

    public var effective: EffectiveConfig { Self.effective(from: user) }

    public static func effective(from user: UserConfig) -> EffectiveConfig {
        var entries = Defaults.entries.mapValues { ResolvedEntry(entry: $0, builtIn: true) }
        for (id, entry) in user.entries { entries[id] = ResolvedEntry(entry: entry, builtIn: false) }
        return EffectiveConfig(trigger: user.trigger ?? .cmdK, entries: entries, patterns: user.patterns ?? Defaults.patterns,
                               showFallThroughToast: user.showFallThroughToast ?? true,
                               easyMatching: user.easyMatching ?? true)
    }

    /// Reads the file. A missing file means defaults; a broken one means defaults plus `loadError`.
    /// Never writes.
    public func load() {
        loadError = nil
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            user = UserConfig()
            return
        }
        do {
            user = try JSONDecoder().decode(UserConfig.self, from: Data(contentsOf: fileURL))
        } catch {
            user = UserConfig()
            loadError = "Couldn't read \(fileURL.path): \(error.localizedDescription). Using defaults until it's fixed."
        }
    }

    /// The file on disk doesn't parse; saving over it would lose the user's settings.
    public struct BrokenFile: Error, CustomStringConvertible {
        public let description: String
    }

    /// Re-reads the file, applies the change, and writes it back, so hand edits made while the app
    /// runs survive. Refuses (throws `BrokenFile`) when the file on disk doesn't parse.
    public func update(_ change: (inout UserConfig) -> Void) throws {
        var current = UserConfig()
        if FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                current = try JSONDecoder().decode(UserConfig.self, from: Data(contentsOf: fileURL))
            } catch {
                let message = "Couldn't read \(fileURL.path): \(error.localizedDescription). Fix the file, or replace it (a backup is kept)."
                loadError = message
                throw BrokenFile(description: message)
            }
        }
        change(&current)
        try save(current)
    }

    /// Moves the broken file aside (config.json.broken-<date>) and writes `newUser`. Returns the backup's URL.
    @discardableResult
    public func replaceBrokenFile(with newUser: UserConfig) throws -> URL {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = fileURL.deletingLastPathComponent().appendingPathComponent(fileURL.lastPathComponent + ".broken-" + stamp)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.moveItem(at: fileURL, to: backup)
        }
        try save(newUser)
        return backup
    }

    public func save(_ newUser: UserConfig) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(newUser).write(to: fileURL, options: .atomic)
        user = newUser
        loadError = nil
    }
}
