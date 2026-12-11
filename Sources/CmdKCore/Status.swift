import Foundation

/// Whether the trigger works right now, and if not, why. Shown by the menu bar icon and menu.
public enum CmdKStatus: Equatable, Sendable {
    case on
    case paused
    case needsPermission
    case tapOff
    /// Some app holds Secure Input (a password field, or a terminal's Secure Keyboard Entry):
    /// macOS hides every key from CmdK until it lets go. The app's name when known.
    case secureInput(String?)

    public init(hasPermission: Bool, tapRunning: Bool, secureInputApp: String?, paused: Bool, secureInputOn: Bool = false) {
        if !hasPermission { self = .needsPermission }
        else if !tapRunning { self = .tapOff }
        else if paused { self = .paused }
        else if secureInputApp != nil || secureInputOn { self = .secureInput(secureInputApp) }
        else { self = .on }
    }

    public var isOK: Bool { self == .on }

    public func message(trigger: Shortcut) -> String {
        let k = trigger.display
        switch self {
        case .on: return "\(k) is on"
        case .paused: return "\(k) is paused"
        case .needsPermission: return "\(k) needs Accessibility permission"
        case .tapOff: return "\(k) is off: macOS stopped the key listener"
        case .secureInput(let app?): return "\(k) is blocked: \(app) has Secure Keyboard Entry on"
        case .secureInput(nil): return "\(k) is blocked: a password field has Secure Input on"
        }
    }
}

/// One line for the menu: what the trigger does in the front app.
public enum MenuSummary {
    public static func line(_ d: Decision, trigger: Shortcut) -> String {
        let k = trigger.display
        let path: ([String]) -> String = { $0.joined(separator: " › ") }
        switch d.layer {
        case .saved:
            switch d.action {
            case .runMenuPath(let p): return "\(k) opens \(path(p))"
            case .post(let s): return "\(k) sends \(s.display)"
            case .letThrough: return "\(k) goes to the app"
            }
        case .pattern(let m): return "\(k) opens \(path(m.item.path)) (found)"
        case .passThrough: return "\(k) goes to the app (its own palette)"
        case .nothingFound: return "No palette found: \(k) goes to the app"
        case .notReadYet: return "Menus not read yet: \(k) goes to the app"
        case .noFrontApp: return "No app in front"
        }
    }
}
