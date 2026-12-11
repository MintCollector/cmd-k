import Foundation

/// The filters above the Settings app list.
public enum AppFilter: String, CaseIterable, Sendable {
    case open, assigned, noPalette, all

    public var title: String {
        switch self {
        case .open: return "Open"
        case .assigned: return "Assigned"
        case .noPalette: return "No Palette"
        case .all: return "All"
        }
    }

    /// Whether the list must include apps that aren't running.
    public var needsEveryKnownApp: Bool { self != .open }

    public func includes(_ d: Decision, running: Bool) -> Bool {
        switch self {
        case .open: return running
        case .all: return true
        case .assigned:
            switch d.layer {
            case .saved, .passThrough: return true
            default: return false
            }
        case .noPalette:
            switch d.layer {
            case .nothingFound, .notReadYet: return true
            default: return false
            }
        }
    }
}
