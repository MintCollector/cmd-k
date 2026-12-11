import AppKit
import ApplicationServices
import CmdKCore

extension AX {
    /// The app's focused window: whether it has one (nil when it can't tell), and its title and role.
    static func focusedWindow(pid: Int32, timeout: Float) -> (has: Bool?, info: WindowInfo?) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        var v: CFTypeRef?
        switch AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &v) {
        case .success:
            guard let v, CFGetTypeID(v) == AXUIElementGetTypeID() else { return (true, nil) }
            let win = v as! AXUIElement
            let role = (attr(win, kAXSubroleAttribute) as? String) ?? (attr(win, kAXRoleAttribute) as? String) ?? ""
            return (true, WindowInfo(title: title(win), role: role))
        case .noValue:
            return (false, nil)
        default:
            return (nil, nil)
        }
    }
}

/// Reads what the Inspector shows, live. Off the main thread: every read can wait on a busy app.
public enum InspectorProbe {
    /// `includeMenus`: re-read the whole menu bar; otherwise keep `previous`'s menus.
    public static func read(front: AppIdentity, config: EffectiveConfig, cache: MenuCache,
                            includeMenus: Bool, previous: InspectorReading?, timeout: Float = 0.5) -> InspectorReading {
        let decision = Resolver.decide(bundleID: front.bundleID, config: config, cache: cache.entry(for: front.bundleID))
        let keyboard = AX.keyboardPid()
        let window = AX.focusedWindow(pid: front.pid, timeout: timeout)
        var facts = LiveFacts(keyboardPid: keyboard, hasWindow: window.has)
        if case .runMenuPath(let path) = decision.action {
            facts.item = AX.itemState(AX.find(path: path, pid: front.pid, timeout: timeout))
        }
        let (judged, own) = InspectorReading.judge(facts, target: front.pid,
                                                    ownPid: ProcessInfo.processInfo.processIdentifier)
        var reading = InspectorReading(frontApp: front, keyboardPid: keyboard, frontWindow: window.info, facts: judged,
                                       decision: decision, ownKeyboard: own, readAt: Date())
        if let keyboard {
            reading.keyboardName = NSRunningApplication(processIdentifier: keyboard)?.localizedName
            reading.keyboardWindow = keyboard == front.pid ? window.info : AX.focusedWindow(pid: keyboard, timeout: timeout).info
        }
        if includeMenus || previous?.frontApp != front {
            do { reading.menus = try AXMenuReader(timeout: timeout).readTree(pid: front.pid) } catch {
                reading.menusError = "Couldn't read menus: \(error)"
            }
        } else if let previous {
            reading.menus = previous.menus
            reading.menusError = previous.menusError
        }
        return reading
    }
}
