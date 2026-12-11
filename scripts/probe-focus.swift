// Prints, for every press of ⌘K, where macOS says the key is headed and what Accessibility reports,
// with how long each read took. Listen-only: it never changes a key.
//
//   swift scripts/probe-focus.swift
//
// The terminal running it needs Input Monitoring (for the tap) and Accessibility (for the reads).
import AppKit
import ApplicationServices

func name(_ pid: Int32) -> String {
    guard pid > 0 else { return "-" }
    return NSRunningApplication(processIdentifier: pid)?.localizedName ?? "pid \(pid)"
}

func timed<T>(_ f: () -> T) -> (T, Double) {
    let s = DispatchTime.now().uptimeNanoseconds
    let v = f()
    return (v, Double(DispatchTime.now().uptimeNanoseconds - s) / 1e6)
}

func report(target: Int32) {
    let front = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
    let sys = AXUIElementCreateSystemWide()
    let (kb, kbMs): (Int32?, Double) = timed {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(sys, kAXFocusedApplicationAttribute as CFString, &v)
        guard err == .success, let v else { return nil }
        var pid: pid_t = 0
        AXUIElementGetPid(v as! AXUIElement, &pid)
        return pid
    }
    let (win, winMs): (String, Double) = timed {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(front), kAXFocusedWindowAttribute as CFString, &v)
        switch err {
        case .success: return "yes"
        case .noValue: return "no"
        default: return "err \(err.rawValue)"
        }
    }
    print(String(format: "target %@ | front %@ | keyboard %@ (%.3f ms) | window %@ (%.3f ms)",
                 name(target), name(front), kb.map(name) ?? "can't tell", kbMs, win, winMs))
}

let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .keyDown, event.getIntegerValueField(.keyboardEventKeycode) == 40,
       event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl]) == .maskCommand,
       event.getIntegerValueField(.keyboardEventAutorepeat) == 0,
       event.getIntegerValueField(.eventSourceUserData) != 0x434D444B { // not CmdK's own re-send
        let target = Int32(event.getIntegerValueField(.eventTargetUnixProcessID))
        DispatchQueue.main.async { report(target: target) }
    }
    return Unmanaged.passUnretained(event)
}

guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                                  eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
                                  callback: callback, userInfo: nil) else {
    print("Couldn't listen to keys: give this terminal Input Monitoring (System Settings › Privacy & Security).")
    exit(1)
}
print("Accessibility allowed: \(AXIsProcessTrusted()). Press ⌘K anywhere; Ctrl-C to stop.")
CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
CGEvent.tapEnable(tap: tap, enable: true)
CFRunLoopRun()
