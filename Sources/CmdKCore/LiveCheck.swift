import Foundation

/// What the runner (or the Inspector) read live just before acting. nil means "can't tell":
/// the read failed or wasn't made, and CmdK then acts as if the check passed.
public struct LiveFacts: Equatable, Sendable {
    /// The app that has the keyboard (system-wide focused app).
    public var keyboardPid: Int32?
    /// Whether the app CmdK decided for has a focused window.
    public var hasWindow: Bool?
    /// The palette menu item, for menu paths only.
    public var item: ItemState?

    public init(keyboardPid: Int32? = nil, hasWindow: Bool? = nil, item: ItemState? = nil) {
        self.keyboardPid = keyboardPid
        self.hasWindow = hasWindow
        self.item = item
    }
}

public enum ItemState: Equatable, Sendable { case enabled, disabled, missing }

/// Why the trigger goes on to the app instead of CmdK acting.
public enum Resend: Equatable, Sendable {
    case keyboardElsewhere(pid: Int32)
    case noWindow
    case itemDisabled
    case itemMissing
}

public enum Verdict: Equatable, Sendable {
    case run
    case resend(Resend)
}

/// Turns a decision plus live facts into the final step. Pure, so the runner and the Inspector agree.
public enum LiveCheck {
    public static func verdict(action: Action, pid: Int32, facts: LiveFacts) -> Verdict {
        guard action != .letThrough else { return .run }
        if let kb = facts.keyboardPid, kb != pid { return .resend(.keyboardElsewhere(pid: kb)) }
        if facts.hasWindow == false { return .resend(.noWindow) }
        if case .runMenuPath = action {
            switch facts.item {
            case .disabled?: return .resend(.itemDisabled)
            case .missing?: return .resend(.itemMissing)
            default: break
            }
        }
        return .run
    }

    /// Reads the facts one at a time, keyboard, window, then item, and stops at the first that decides:
    /// a busy app is never waited on once the answer is known. Nothing is read for `.letThrough`.
    /// `checkKeyboard` false skips the keyboard (the Test button brings the app forward itself).
    public static func gather(action: Action, pid: Int32, checkKeyboard: Bool = true,
                              keyboard: () -> Int32?, window: () -> Bool?, item: () -> ItemState?) -> LiveFacts {
        var facts = LiveFacts()
        guard action != .letThrough else { return facts }
        if checkKeyboard {
            facts.keyboardPid = keyboard()
            if verdict(action: action, pid: pid, facts: facts) != .run { return facts }
        }
        facts.hasWindow = window()
        if verdict(action: action, pid: pid, facts: facts) != .run { return facts }
        if case .runMenuPath = action { facts.item = item() }
        return facts
    }

    public static func explain(_ r: Resend, app: String, keyboardApp: String?) -> String {
        switch r {
        case .keyboardElsewhere: return "Goes on to \(keyboardApp ?? "another app"): the keyboard isn't in \(app)"
        case .noWindow: return "Goes on to \(app): no window is open"
        case .itemDisabled: return "Goes on to \(app): its palette item is greyed out"
        case .itemMissing: return "Goes on to \(app): its palette item is gone"
        }
    }
}

/// One press of the trigger, as it played out. The Inspector shows the last one.
public struct TriggerRecord: Equatable, Sendable {
    public var at: Date
    public var pid: Int32
    public var action: Action
    public var verdict: Verdict
    public var checkMilliseconds: Double
    /// Let through by the key listener because the key was headed to another app: nothing taken.
    public var untouched: Bool
    /// Names, filled in when recorded, so the record still reads right after the apps quit.
    public var appName: String?
    public var keyboardName: String?

    public init(at: Date, pid: Int32, action: Action, verdict: Verdict, checkMilliseconds: Double, untouched: Bool = false,
                appName: String? = nil, keyboardName: String? = nil) {
        self.at = at
        self.pid = pid
        self.action = action
        self.verdict = verdict
        self.checkMilliseconds = checkMilliseconds
        self.untouched = untouched
        self.appName = appName
        self.keyboardName = keyboardName
    }
}
