import ApplicationServices
import CmdKCore
import Foundation

/// Carries out a decision: posts shortcuts and presses menu items, off the event tap.
public final class ActionRunner {
    /// "CMDK": marks events we post so the tap ignores them.
    public static let marker: Int64 = 0x434D444B

    private let queue = DispatchQueue(label: "cmdk.runner", qos: .userInteractive)
    public var timeout: Float = 0.5
    /// A job that waited longer than this (behind a hung app) is dropped: by then another app may be
    /// in front, and the keys would land there.
    public var maxQueueDelay: TimeInterval = 1.0

    public init() {}

    /// Checks live (keyboard, window, menu item), then acts or sends the trigger on to the app.
    /// `done` gets the verdict and how long the checks took, in ms.
    /// `checkKeyboard` false skips the keyboard check (the Test button brings the app forward itself).
    public func run(_ action: Action, pid: Int32, trigger: Shortcut, checkKeyboard: Bool = true,
                    done: @escaping @Sendable (Verdict, Double) -> Void = { _, _ in }) {
        let queued = DispatchTime.now()
        queue.async { [timeout, maxQueueDelay] in
            let waited = Double(DispatchTime.now().uptimeNanoseconds - queued.uptimeNanoseconds) / 1e9
            guard waited <= maxQueueDelay else { return }
            let start = DispatchTime.now().uptimeNanoseconds
            let (facts, item) = Self.facts(for: action, pid: pid, timeout: timeout, checkKeyboard: checkKeyboard)
            let verdict = LiveCheck.verdict(action: action, pid: pid, facts: facts)
            let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
            switch (verdict, action) {
            case (.resend, _):
                Self.post(trigger) // the app (or the panel with the keyboard) still gets the key
            case (.run, .letThrough):
                break
            case (.run, .post(let s)):
                Self.post(s)
            case (.run, .runMenuPath):
                if let item, let s = AX.shortcut(item) {
                    Self.post(s)
                } else if let item {
                    AXUIElementPerformAction(item, kAXPressAction as CFString)
                } else {
                    Self.post(trigger)
                }
            }
            done(verdict, ms)
        }
    }

    /// The live facts a decision is checked against, one Accessibility read each, stopping at the first
    /// that decides (`LiveCheck.gather`), plus the menu item for a menu path.
    public static func facts(for action: Action, pid: Int32, timeout: Float = 0.5,
                             checkKeyboard: Bool = true) -> (LiveFacts, AXUIElement?) {
        var element: AXUIElement?
        let facts = LiveCheck.gather(action: action, pid: pid, checkKeyboard: checkKeyboard,
                                     keyboard: { AX.keyboardPid() },
                                     window: { AX.hasFocusedWindow(pid: pid, timeout: timeout) },
                                     item: {
                                         guard case .runMenuPath(let path) = action else { return nil }
                                         element = AX.find(path: path, pid: pid, timeout: timeout)
                                         return AX.itemState(element)
                                     })
        return (facts, element)
    }

    /// Caps every Accessibility call in this process (the per-element default is about 6s).
    public static func setGlobalAXTimeout(_ seconds: Float = 1.0) {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), seconds)
    }

    public static func post(_ s: Shortcut) {
        guard let source = CGEventSource(stateID: .privateState) else { return }
        source.userData = marker
        var flags: CGEventFlags = []
        if s.modifiers.contains(.command) { flags.insert(.maskCommand) }
        if s.modifiers.contains(.shift) { flags.insert(.maskShift) }
        if s.modifiers.contains(.option) { flags.insert(.maskAlternate) }
        if s.modifiers.contains(.control) { flags.insert(.maskControl) }
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: s.keyCode, keyDown: down) else { continue }
            e.flags = flags
            e.post(tap: .cghidEventTap)
        }
    }
}
