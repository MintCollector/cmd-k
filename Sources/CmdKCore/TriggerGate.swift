import Foundation

public struct KeyEventInfo: Sendable {
    public var keyCode: UInt16
    public var modifiers: Modifiers
    public var isKeyDown: Bool
    public var isRepeat: Bool
    /// Posted by us (marked with the CMDK user-data value).
    public var isOurs: Bool

    public init(keyCode: UInt16, modifiers: Modifiers, isKeyDown: Bool, isRepeat: Bool, isOurs: Bool) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.isKeyDown = isKeyDown
        self.isRepeat = isRepeat
        self.isOurs = isOurs
    }
}

/// Decides, per key event, whether to swallow it. One decision per press of the trigger;
/// the repeats and key-up of a swallowed press are swallowed with it.
public final class TriggerGate {
    public var trigger: Shortcut
    private var held: UInt16?

    public init(trigger: Shortcut) {
        self.trigger = trigger
    }

    /// Forgets a held key, e.g. after the tap was disabled and key-ups may have been missed.
    public func reset() { held = nil }

    public func handle(_ e: KeyEventInfo, decide: () -> Bool) -> Bool {
        if e.isOurs { return false }
        if let held, e.keyCode == held {
            if !e.isKeyDown { self.held = nil; return true }
            if e.isRepeat { return true }
            // A fresh press while we think the key is still held: its key-up was lost. Start over.
            self.held = nil
        }
        guard e.isKeyDown, !e.isRepeat, e.keyCode == trigger.keyCode, e.modifiers == trigger.modifiers else {
            return false
        }
        let swallow = decide()
        if swallow { held = e.keyCode }
        return swallow
    }
}
