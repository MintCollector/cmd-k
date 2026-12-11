#if DEBUG
import AppKit
import CmdKCore
import SwiftUI

/// `make snapshots`: renders every Settings pane, the pairing sheet, a pattern's hits and the toast
/// to PNGs, in light and dark mode, then quits. Offscreen, so it needs no screen or permission.
/// Debug builds only. Sample menus go into a throwaway home (`CFFIXED_USER_HOME`), never a real one.
@MainActor
enum Snapshots {
    static func run(into dir: String) {
        guard let home = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"], isThrowaway(home) else {
            print("snapshots: set CFFIXED_USER_HOME to an empty throwaway folder (make snapshots does)")
            exit(1)
        }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        seedMenus()

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let controller = AppController()
        let entries = controller.cache.allEntries()
        let reports = PatternMatcher.allHits(patterns: controller.config.patterns, easy: controller.config.easyMatching,
                                             entries: entries, hasRule: { controller.config.entries[$0] != nil })
        let trigger = controller.config.trigger.display
        let (sample, sampleTrigger) = inspectorSample(controller)
        controller.freezeInspector(sample, last: sampleTrigger)

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            for section in SettingsSection.allCases {
                for (sizeName, size) in [("", Theme.Layout.windowDefault), ("-small", Theme.Layout.windowMin)] {
                    render(SettingsView(section: section).environmentObject(controller), size: size, appearance: appearance,
                           to: out.appendingPathComponent("\(section.rawValue)\(sizeName)-\(name).png"))
                }
            }
            for (id, file) in [("com.microsoft.VSCode", "rule"), ("com.example.Sketchbook", "pattern"), ("com.apple.TextEdit", "none")] {
                render(AppsPane(selection: id).environmentObject(controller),
                       size: CGSize(width: Theme.Layout.windowDefault.width - Theme.Layout.sidebarIdeal,
                                    height: Theme.Layout.windowDefault.height),
                       appearance: appearance, to: out.appendingPathComponent("app-\(file)-\(name).png"))
            }
            render(InspectorPane(fixed: sample, fixedTrigger: sampleTrigger, locked: true).environmentObject(controller),
                   size: CGSize(width: Theme.Layout.windowDefault.width - Theme.Layout.sidebarIdeal,
                                height: Theme.Layout.windowDefault.height),
                   appearance: appearance, to: out.appendingPathComponent("inspector-locked-\(name).png"))
            render(SetPairingSheet(bundleID: "com.apple.TextEdit", name: "TextEdit") {}.environmentObject(controller),
                   size: Theme.Layout.sheet, appearance: appearance, to: out.appendingPathComponent("sheet-\(name).png"))
            // Pattern 1 picks palettes; pattern 5 (open quickly) is ambiguous in Nova.
            for i in [0, 4] where controller.config.patterns.indices.contains(i) {
                render(PatternHitsView(pattern: controller.config.patterns[i], number: i + 1, report: reports[i], trigger: trigger),
                       size: CGSize(width: Theme.Layout.windowDefault.width - Theme.Layout.sidebarIdeal, height: 320), // design-ok: image size
                       appearance: appearance, to: out.appendingPathComponent("hits-\(i + 1)-\(name).png"))
            }
            // Word keys must stay on one line ("Space", not "Spac/e").
            let keys = VStack(alignment: .leading, spacing: Theme.Space.m) {
                ForEach([false, true], id: \.self) { large in
                    HStack(spacing: Theme.Space.xs) {
                        Keycap(label: "⌥", large: large, tone: .brand)
                        Keycap(label: "Space", large: large, tone: .brand)
                        Keycap(label: "Return", large: large)
                    }
                }
            }
            render(keys.padding(Theme.Space.xl), size: nil, appearance: appearance, to: out.appendingPathComponent("keycaps-\(name).png"))
            let toast = ToastView(title: "No palette in TextEdit", detail: "\(trigger) passed through · set one from the ⌘ menu")
            render(toast.padding(Theme.Space.xl), size: nil, appearance: appearance, to: out.appendingPathComponent("toast-\(name).png"))
        }
        print("snapshots: wrote \(dir)")
        exit(0)
    }

    /// Floe's launcher open over VS Code: the keyboard is elsewhere, so ⌘K goes on to Floe.
    private static func inspectorSample(_ controller: AppController) -> (InspectorReading, TriggerRecord) {
        let vscode = AppIdentity(pid: 4242, bundleID: "com.microsoft.VSCode", version: "1", name: "Code")
        let path = ["View", "Command Palette…"]
        var menus = controller.cache.entry(for: vscode.bundleID)?.tree ?? []
        if let i = menus.firstIndex(where: { $0.title == "File" }), let j = menus[i].children.firstIndex(where: { $0.title == "Save" }) {
            menus[i].children[j].enabled = false
        }
        let reading = InspectorReading(
            frontApp: vscode, keyboardPid: 777, keyboardName: "Floe",
            keyboardWindow: WindowInfo(title: "", role: "AXSystemDialog"),
            frontWindow: WindowInfo(title: "AppController.swift — cmd-k", role: "AXStandardWindow"),
            facts: LiveFacts(keyboardPid: 777, hasWindow: true, item: .enabled),
            decision: Decision(action: .runMenuPath(path), layer: .saved(builtIn: true)),
            menus: menus, readAt: Date(timeIntervalSince1970: 1_797_000_000)) // design-ok: a fixed time
        let record = TriggerRecord(at: Date(timeIntervalSince1970: 1_797_000_000), pid: vscode.pid, // design-ok: a fixed time
                                   action: .runMenuPath(path), verdict: .resend(.keyboardElsewhere(pid: 777)),
                                   checkMilliseconds: 0.84, appName: "Code", keyboardName: "Floe") // design-ok: sample timing
        return (reading, record)
    }

    /// A home we may write sample menus into: not the real one, and holding no CmdK settings.
    private static func isThrowaway(_ home: String) -> Bool {
        guard !home.isEmpty, let pw = getpwuid(getuid()) else { return false }
        let real = URL(fileURLWithPath: String(cString: pw.pointee.pw_dir)).standardizedFileURL.resolvingSymlinksInPath()
        let fixed = URL(fileURLWithPath: home).standardizedFileURL.resolvingSymlinksInPath()
        let support = ConfigStore.defaultURL.deletingLastPathComponent()
        return fixed != real && !FileManager.default.fileExists(atPath: support.path)
    }

    /// Lays a view out in an offscreen window, lets SwiftUI settle, and writes what it drew.
    private static func render(_ view: some View, size: CGSize?, appearance: NSAppearance.Name, to url: URL) {
        let host = NSHostingView(rootView: view.background(.windowBackground))
        let frame = NSRect(origin: .zero, size: size ?? host.fittingSize)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000)) // design-ok: off screen
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        window.orderOut(nil)
    }

    /// Sample menus: rules (VS Code, Ghostty), a pattern pick (Sketchbook, made up), an ambiguous pattern (Nova) and no
    /// palette (TextEdit).
    private static func seedMenus() {
        func key(_ code: UInt16, _ mods: Modifiers = .command) -> Shortcut { Shortcut(keyCode: code, modifiers: mods) }
        func menu(_ title: String, _ items: [(String, Shortcut?)], under parent: [String] = []) -> MenuItem {
            let path = parent + [title]
            return MenuItem(title: title, path: path, shortcut: nil, enabled: true, children: items.map {
                MenuItem(title: $0.0, path: path + [$0.0], shortcut: $0.1, enabled: true, children: [])
            })
        }
        let shiftCmd: Modifiers = [.shift, .command]
        let apps: [(String, String, [MenuItem])] = [
            ("com.microsoft.VSCode", "Code", [
                menu("Code", [("About Visual Studio Code", nil), ("Settings…", key(43))]),
                menu("File", [("New File", key(45)), ("Open…", key(31)), ("Save", key(1))]),
                menu("Edit", [("Undo", key(6)), ("Redo", key(6, shiftCmd)), ("Find", key(3))]),
                menu("View", [("Command Palette…", key(35, shiftCmd)), ("Open View…", nil), ("Explorer", key(19, shiftCmd))]),
                menu("Help", [("Show All Commands", key(35, shiftCmd)), ("Documentation", nil)]),
            ]),
            ("com.mitchellh.ghostty", "Ghostty", [
                menu("Ghostty", [("About Ghostty", nil), ("Settings…", key(43))]),
                menu("File", [("New Window", key(45)), ("New Tab", key(17)), ("Close", key(13))]),
                menu("View", [("Command Palette", key(35, shiftCmd)), ("Toggle Full Screen", key(3, [.control, .command]))]),
            ]),
            ("com.example.Sketchbook", "Sketchbook", [
                menu("File", [("New File", key(45)), ("Open…", key(31))]),
                menu("Tools", [("Command Palette…", key(35, shiftCmd)), ("Build", key(11))]),
            ]),
            ("com.panic.Nova", "Nova", [
                menu("File", [("New File…", key(45)), ("Open Quickly…", key(31, shiftCmd)), ("Close Window", key(13, shiftCmd))]),
                menu("Navigate", [("Open Quickly in New Tab…", nil), ("Reveal in Project Navigator", key(38, shiftCmd))]),
            ]),
            ("com.apple.TextEdit", "TextEdit", [
                menu("File", [("New", key(45)), ("Open…", key(31)), ("Save…", key(1))]),
                menu("Edit", [("Undo", key(6)), ("Cut", key(7)), ("Copy", key(8)), ("Paste", key(9))]),
                menu("Format", [("Show Fonts", key(17)), ("Bold", key(11)), ("Italic", key(34))]),
            ]),
        ]
        var entries: [String: CacheEntry] = [:]
        for (id, name, tree) in apps {
            let count = tree.flattened().filter { $0.children.isEmpty }.count
            entries[id] = CacheEntry(bundleID: id, version: "1", tree: tree, itemCount: count, readMilliseconds: 1,
                                     lookup: .nothingFound, readAt: Date(), name: name)
        }
        let url = MenuCache.defaultURL
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(entries).write(to: url)
    }
}
#endif
