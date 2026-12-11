import Foundation

/// One row of the Flow (debug) view.
public struct FlowRow: Identifiable, Equatable {
    public var id: String { app.bundleID }
    public var app: AppIdentity
    public var decision: Decision
    public var reason: String
    public var itemCount: Int?
    public var readMilliseconds: Double?
    public var error: String?
}

public enum FlowModel {
    static func join(_ path: [String]) -> String { path.joined(separator: " › ") }

    public static func reason(for d: Decision, config: EffectiveConfig) -> String {
        let key = config.trigger.display
        let builtIn = { (b: Bool) in b ? " (built-in)" : "" }
        var text: String
        switch d.layer {
        case .saved(let b):
            switch d.action {
            case .post(let s): text = "Layer 1: saved shortcut \(s.display)\(builtIn(b))"
            case .runMenuPath(let p): text = "Layer 1: saved menu path \(join(p))\(builtIn(b))"
            case .letThrough: text = "Layer 1: saved\(builtIn(b))"
            }
        case .passThrough(let b):
            text = "Layer 2: pass through\(builtIn(b))"
        case .pattern(let m):
            let regex = config.patterns.indices.contains(m.patternIndex) ? config.patterns[m.patternIndex].regex : "?"
            text = "Layer 3: pattern #\(m.patternIndex + 1) \(regex) → \(join(m.item.path))"
        case .nothingFound:
            text = "No palette found: \(key) passes through"
        case .notReadYet:
            text = "Menus not read yet: \(key) passes through"
        case .noFrontApp:
            text = "No app in front: \(key) passes through"
        }
        if let broken = d.brokenSavedPath { text += " — saved path \(join(broken)) is missing" }
        return text
    }

    public static func rows(apps: [AppIdentity], config: EffectiveConfig, cache: MenuCache) -> [FlowRow] {
        apps.map { app in
            let entry = cache.entry(for: app.bundleID)
            let d = Resolver.decide(bundleID: app.bundleID, config: config, cache: entry)
            return FlowRow(app: app, decision: d, reason: reason(for: d, config: config),
                           itemCount: entry?.itemCount, readMilliseconds: entry?.readMilliseconds,
                           error: cache.lastError(for: app.bundleID))
        }
        .sorted { ($0.app.name.lowercased(), $0.app.bundleID) < ($1.app.name.lowercased(), $1.app.bundleID) }
    }
}
