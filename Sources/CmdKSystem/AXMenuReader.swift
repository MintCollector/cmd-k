import AppKit
import ApplicationServices
import CmdKCore

public struct AXMenuReadError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

/// Small Accessibility helpers shared by the reader and the runner.
enum AX {
    static func attr(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
    }
    static func children(_ el: AXUIElement) -> [AXUIElement] { (attr(el, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
    static func title(_ el: AXUIElement) -> String { (attr(el, kAXTitleAttribute) as? String) ?? "" }
    static func enabled(_ el: AXUIElement) -> Bool { (attr(el, kAXEnabledAttribute) as? Bool) ?? true }

    /// A menu bar item or menu item's own items (through its AXMenu child).
    static func subitems(_ el: AXUIElement) -> [AXUIElement] { children(el).flatMap { children($0) } }

    /// Like `attr`, but a real failure (app hung, quitting, element gone) throws instead of reading as "absent".
    static func strictAttr(_ el: AXUIElement, _ name: String) throws -> CFTypeRef? {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(el, name as CFString, &v)
        switch err {
        case .success: return v
        case .noValue, .attributeUnsupported: return nil
        default: throw AXMenuReadError("reading \(name) failed (AX error \(err.rawValue))")
        }
    }
    static func strictChildren(_ el: AXUIElement) throws -> [AXUIElement] {
        (try strictAttr(el, kAXChildrenAttribute) as? [AXUIElement]) ?? []
    }
    static func strictSubitems(_ el: AXUIElement) throws -> [AXUIElement] {
        try strictChildren(el).flatMap { try strictChildren($0) }
    }

    static func menuBar(pid: Int32, timeout: Float) throws -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        var ref: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &ref)
        guard err == .success, let ref, CFGetTypeID(ref) == AXUIElementGetTypeID() else {
            throw AXMenuReadError("menu bar unavailable (AX error \(err.rawValue))")
        }
        return ref as! AXUIElement
    }

    /// The menu item's own shortcut. The character is preferred; the virtual key is a fallback.
    static func shortcut(_ el: AXUIElement) -> Shortcut? {
        let raw = (attr(el, kAXMenuItemCmdModifiersAttribute) as? Int) ?? 0
        var mods: Modifiers = []
        if raw & 1 != 0 { mods.insert(.shift) }
        if raw & 2 != 0 { mods.insert(.option) }
        if raw & 4 != 0 { mods.insert(.control) }
        if raw & 8 == 0 { mods.insert(.command) }
        if let ch = attr(el, kAXMenuItemCmdCharAttribute) as? String, !ch.isEmpty {
            if let code = KeyNames.keyCode(forCharacter: ch) { return Shortcut(keyCode: code, modifiers: mods) }
        }
        if let vk = attr(el, kAXMenuItemCmdVirtualKeyAttribute) as? Int, vk > 0 {
            return Shortcut(keyCode: UInt16(vk), modifiers: mods)
        }
        return nil
    }

    /// The app that has the keyboard, by the system's account; nil when it can't tell.
    static func keyboardPid() -> Int32? {
        guard let el = attr(AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute),
              CFGetTypeID(el) == AXUIElementGetTypeID() else { return nil }
        var pid: pid_t = 0
        return AXUIElementGetPid(el as! AXUIElement, &pid) == .success && pid > 0 ? pid : nil
    }

    /// Whether the app has a focused window; nil when it can't tell (app busy, no access).
    static func hasFocusedWindow(pid: Int32, timeout: Float) -> Bool? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        var v: CFTypeRef?
        switch AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &v) {
        case .success: return true
        case .noValue: return false
        default: return nil
        }
    }

    static func itemState(_ el: AXUIElement?) -> ItemState {
        guard let el else { return .missing }
        return enabled(el) ? .enabled : .disabled
    }

    /// Walks only the given path of titles.
    static func find(path: [String], pid: Int32, timeout: Float) -> AXUIElement? {
        guard let bar = try? menuBar(pid: pid, timeout: timeout) else { return nil }
        var level = children(bar)
        var found: AXUIElement?
        for (i, title) in path.enumerated() {
            guard let next = MenuTitle.pick(level, matching: title, title: { AX.title($0) }) else { return nil }
            found = next
            if i < path.count - 1 { level = subitems(next) }
        }
        return found
    }
}

/// Reads an app's whole menu bar through Accessibility, skipping the Apple menu.
public struct AXMenuReader: MenuReading {
    public var timeout: Float
    public var maxItems: Int

    public init(timeout: Float = 1.0, maxItems: Int = 5000) {
        self.timeout = timeout
        self.maxItems = maxItems
    }

    public func readTree(pid: Int32) throws -> [MenuItem] {
        let bar = try AX.menuBar(pid: pid, timeout: timeout)
        var count = 0
        func build(_ el: AXUIElement, parent: [String]) throws -> MenuItem? {
            let title = (try AX.strictAttr(el, kAXTitleAttribute) as? String) ?? ""
            guard !title.isEmpty else { return nil }
            count += 1
            if count > maxItems { throw AXMenuReadError("more than \(maxItems) menu items") }
            let path = parent + [title]
            let kids = try AX.strictSubitems(el).compactMap { try build($0, parent: path) }
            return MenuItem(title: title, path: path, shortcut: kids.isEmpty ? AX.shortcut(el) : nil,
                            enabled: AX.enabled(el), children: kids)
        }
        let tree = try AX.strictChildren(bar).dropFirst().compactMap { try build($0, parent: []) }
        try MenuTreeCheck.validate(tree)
        return tree
    }
}

extension AppIdentity {
    /// nil for apps without a bundle ID.
    public init?(_ app: NSRunningApplication) {
        guard let id = app.bundleIdentifier else { return nil }
        let info = app.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary } ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? ""
        let build = info["CFBundleVersion"] as? String ?? ""
        self.init(pid: app.processIdentifier, bundleID: id, version: "\(short) (\(build))", name: app.localizedName ?? id)
    }

    /// Every regular (Dock) app that is running.
    public static func running() -> [AppIdentity] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap { AppIdentity($0) }
    }
}
