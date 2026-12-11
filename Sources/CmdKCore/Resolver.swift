import Foundation

public enum Action: Equatable, Sendable {
    case letThrough
    case post(Shortcut)
    /// Find the item live; post its own shortcut if it has one, else press it.
    case runMenuPath([String])
}

public enum Layer: Equatable, Sendable {
    case saved(builtIn: Bool)
    case passThrough(builtIn: Bool)
    case pattern(PatternMatch)
    case nothingFound
    case notReadYet
    case noFrontApp
}

public struct Decision: Equatable, Sendable {
    public var action: Action
    public var layer: Layer
    public var brokenSavedPath: [String]?

    public init(action: Action, layer: Layer, brokenSavedPath: [String]? = nil) {
        self.action = action
        self.layer = layer
        self.brokenSavedPath = brokenSavedPath
    }

    public var swallows: Bool { action != .letThrough }

    /// The trigger fell through without anyone choosing that (no palette found, or menus not read yet).
    /// Deliberate pass-through stays silent.
    public var notifiesFallThrough: Bool {
        switch layer {
        case .nothingFound, .notReadYet: return true
        default: return false
        }
    }
}

/// Runs the layers. Pure: uses saved config and cached menus only, so it is safe inside the event tap.
public enum Resolver {
    public static func decide(bundleID: String?, config: EffectiveConfig, cache: CacheEntry?) -> Decision {
        guard let bundleID else { return Decision(action: .letThrough, layer: .noFrontApp) }
        var broken: [String]?

        if let resolved = config.entries[bundleID] {
            let layer = Layer.saved(builtIn: resolved.builtIn)
            switch resolved.entry {
            case .shortcut(let s):
                return Decision(action: .post(s), layer: layer)
            case .passThrough:
                let action: Action = config.trigger == .cmdK ? .letThrough : .post(.cmdK)
                return Decision(action: action, layer: .passThrough(builtIn: resolved.builtIn))
            case .menuPath(let path):
                if let cache, cache.tree.item(at: path) == nil {
                    broken = path
                } else {
                    return Decision(action: .runMenuPath(path), layer: layer)
                }
            }
        }

        switch cache?.lookup {
        case .found(let m)?:
            return Decision(action: .runMenuPath(m.item.path), layer: .pattern(m), brokenSavedPath: broken)
        case .nothingFound?:
            return Decision(action: .letThrough, layer: .nothingFound, brokenSavedPath: broken)
        case nil:
            return Decision(action: .letThrough, layer: .notReadYet, brokenSavedPath: broken)
        }
    }
}
