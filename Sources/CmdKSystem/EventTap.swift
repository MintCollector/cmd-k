import CmdKCore
import CoreGraphics
import Foundation

/// A keyboard event tap on its own thread, so nothing the main thread does can delay typing.
/// The handler runs on that thread and returns true to swallow the event.
public final class EventTap: @unchecked Sendable {
    private let handler: (KeyEventInfo) -> Bool
    private let onDisabled: () -> Void
    fileprivate var tap: CFMachPort?
    private var thread: Thread?
    public private(set) var isHealthy = false
    /// Called on the main thread.
    public var onHealthChange: ((Bool) -> Void)?

    /// `onDisabled` runs on the tap's thread when macOS disabled the tap (key-ups may have been missed).
    public init(handler: @escaping (KeyEventInfo) -> Bool, onDisabled: @escaping () -> Void = {}) {
        self.handler = handler
        self.onDisabled = onDisabled
    }

    /// False when the tap can't be created (usually: no Accessibility permission yet).
    @discardableResult
    public func start() -> Bool {
        if tap != nil { return true }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                          eventsOfInterest: mask, callback: eventTapCallback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            setHealthy(false)
            return false
        }
        self.tap = tap
        let thread = Thread { [tap] in
            let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "cmdk.event-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        self.thread = thread
        setHealthy(true)
        return true
    }

    /// Turns the tap back on if macOS turned it off; reports the result.
    public func reenable() {
        guard let tap else { return }
        if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
        setHealthy(CGEvent.tapIsEnabled(tap: tap))
    }

    fileprivate func disabled() {
        onDisabled()
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        setHealthy(CGEvent.tapIsEnabled(tap: tap))
    }

    fileprivate func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let info = KeyEventInfo(
            keyCode: UInt16(event.getIntegerValueField(.keyboardEventKeycode)),
            modifiers: Modifiers(rawCGFlags: event.flags.rawValue),
            isKeyDown: type == .keyDown,
            isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            isOurs: event.getIntegerValueField(.eventSourceUserData) == ActionRunner.marker)
        return handler(info)
    }

    private func setHealthy(_ healthy: Bool) {
        DispatchQueue.main.async { [self] in
            guard healthy != isHealthy else { return }
            isHealthy = healthy
            onHealthChange?(healthy)
        }
    }
}

private func eventTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                              userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<EventTap>.fromOpaque(userInfo).takeUnretainedValue()
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
        tap.disabled()
        return Unmanaged.passUnretained(event)
    case .keyDown, .keyUp:
        return tap.handle(type, event) ? nil : Unmanaged.passUnretained(event)
    default:
        return Unmanaged.passUnretained(event)
    }
}
