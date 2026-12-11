import Foundation

/// A window as Accessibility reports it.
public struct WindowInfo: Equatable, Sendable {
    public var title: String
    public var role: String

    public init(title: String, role: String) {
        self.title = title
        self.role = role
    }
}

/// What the Inspector shows: the app CmdK acts for, who has the keyboard, and what the trigger would do.
public struct InspectorReading: Equatable, Sendable {
    public var frontApp: AppIdentity?
    public var keyboardPid: Int32?
    public var keyboardName: String?
    public var keyboardWindow: WindowInfo?
    /// The front app's focused window; nil when it has none (or it can't be read).
    public var frontWindow: WindowInfo?
    public var facts: LiveFacts
    public var decision: Decision?
    /// The front app's live menus; empty when unreadable.
    public var menus: [MenuItem]
    public var menusError: String?
    /// CmdK's own window has the keyboard (the Inspector itself): the facts judge the app as if it had it.
    public var ownKeyboard: Bool
    public var readAt: Date

    public init(frontApp: AppIdentity? = nil, keyboardPid: Int32? = nil, keyboardName: String? = nil,
                keyboardWindow: WindowInfo? = nil, frontWindow: WindowInfo? = nil, facts: LiveFacts = LiveFacts(),
                decision: Decision? = nil, menus: [MenuItem] = [], menusError: String? = nil,
                ownKeyboard: Bool = false, readAt: Date) {
        self.frontApp = frontApp
        self.keyboardPid = keyboardPid
        self.keyboardName = keyboardName
        self.keyboardWindow = keyboardWindow
        self.frontWindow = frontWindow
        self.facts = facts
        self.decision = decision
        self.menus = menus
        self.menusError = menusError
        self.ownKeyboard = ownKeyboard
        self.readAt = readAt
    }

    public var keyboardElsewhere: Bool {
        guard !ownKeyboard, let kb = keyboardPid, let front = frontApp else { return false }
        return kb != front.pid
    }

    /// While CmdK's own window has the keyboard, the target app is judged as if it had it: that is
    /// where the keyboard goes back when you leave Settings. Returns the facts and whether that applied.
    public static func judge(_ facts: LiveFacts, target: Int32, ownPid: Int32) -> (LiveFacts, Bool) {
        guard facts.keyboardPid == ownPid else { return (facts, false) }
        var f = facts
        f.keyboardPid = target
        return (f, true)
    }

    /// The live check's verdict for the current decision.
    public var verdict: Verdict? {
        guard let front = frontApp, let decision else { return nil }
        return LiveCheck.verdict(action: decision.action, pid: front.pid, facts: facts)
    }

    /// What the trigger would do right now, in words.
    public func summary(config: EffectiveConfig) -> String {
        guard let front = frontApp, let decision, let verdict else { return "No app to act on" }
        if case .resend(let r) = verdict { return LiveCheck.explain(r, app: front.name, keyboardApp: keyboardName) }
        switch decision.action {
        case .letThrough: return "Goes to \(front.name) as usual"
        case .post(let s): return "Sends \(s.display)"
        case .runMenuPath(let p): return "Opens \(PatternMatcher.normalize(p.last ?? ""))"
        }
    }
}

/// Which app the Inspector (and the ⌘ menu) looks at.
public enum InspectorTarget {
    /// `front` is nil when CmdK itself is in front: then the last other app, if it still runs.
    public static func pick(front: AppIdentity?, last: AppIdentity?, lastAlive: Bool) -> AppIdentity? {
        front ?? (lastAlive ? last : nil)
    }
}
