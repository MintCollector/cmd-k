import AppKit
import CmdKCore
import CmdKSystem
import Combine
import SwiftUI

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static func main() {
        #if DEBUG
        if let dir = ProcessInfo.processInfo.environment["CMDK_SNAPSHOT_DIR"] { Snapshots.run(into: dir) }
        #endif
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    let controller = AppController()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var frontAtMenuOpen: AppIdentity?
    private var bag: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        // Any published change may change the status; read it on the next turn, once the value is set.
        controller.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.updateIcon() }
            .store(in: &bag)
        updateIcon()
        controller.start()
    }

    /// Opening CmdK again while it runs (Finder, Spotlight, Raycast, `open`) shows Settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    private func updateIcon() {
        let status = controller.status
        let symbol: String
        switch status {
        case .on, .paused: symbol = "command"
        case .secureInput: symbol = "lock"
        case .needsPermission, .tapOff: symbol = "exclamationmark.triangle"
        }
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Cmd-K")
        statusItem.button?.appearsDisabled = status == .paused
        statusItem.button?.toolTip = "Cmd-K: " + status.message(trigger: controller.config.trigger)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let key = controller.config.trigger.display
        let status = controller.status

        // What's going on, and the fix when there is one.
        let header = NSMenuItem(title: status.message(trigger: controller.config.trigger), action: nil, keyEquivalent: "")
        header.isEnabled = false
        if !status.isOK { header.image = symbol(status == .paused ? "pause.circle" : "exclamationmark.triangle") }
        menu.addItem(header)
        switch status {
        case .needsPermission:
            menu.addItem(item("Open Accessibility Settings…", #selector(openAccessibility), symbol: "lock.open"))
        case .tapOff:
            menu.addItem(item("Try Again", #selector(retryTap), symbol: "arrow.clockwise"))
        default: break
        }
        menu.addItem(.separator())

        // The app the trigger would act on.
        frontAtMenuOpen = controller.menuTargetApp()
        if let app = frontAtMenuOpen {
            if #available(macOS 14.0, *) { menu.addItem(.sectionHeader(title: app.name)) }
            let what = NSMenuItem(title: MenuSummary.line(controller.decision(for: app), trigger: controller.config.trigger),
                                  action: nil, keyEquivalent: "")
            what.isEnabled = false
            menu.addItem(what)
            menu.addItem(item("Set \(key) for \(app.name)…", #selector(setPairing), symbol: "keyboard"))
            if controller.menusFile(for: app) != nil {
                menu.addItem(item("Show \(app.name)'s Menus", #selector(showMenusFile), symbol: "doc.text"))
            }
            menu.addItem(.separator())
        }

        menu.addItem(item(controller.paused ? "Resume \(key)" : "Pause \(key)", #selector(togglePause),
                          symbol: controller.paused ? "play.circle" : "pause.circle"))
        menu.addItem(item("Settings…", #selector(openSettings), key: ",", symbol: "gearshape"))
        menu.addItem(.separator())
        menu.addItem(item("Quit Cmd-K", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "", symbol name: String? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        if let name { item.image = symbol(name) }
        return item
    }

    private func symbol(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)
    }

    @objc private func setPairing() {
        controller.pairingTarget = frontAtMenuOpen
        openSettings()
    }

    @objc private func showMenusFile() {
        guard let app = frontAtMenuOpen, let url = controller.menusFile(for: app) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func togglePause() { controller.paused.toggle() }
    @objc private func openAccessibility() { controller.openAccessibilitySettings() }
    @objc private func retryTap() { controller.retryTap() }

    @objc func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView().environmentObject(controller))
            // The window's size is the user's; content never resizes it (a long list would grow it off screen).
            host.sizingOptions = []
            let window = NSWindow(contentViewController: host)
            window.contentMinSize = Theme.Layout.windowMin
            window.title = "Cmd-K"
            window.styleMask.formUnion([.resizable, .fullSizeContentView])
            window.toolbar = NSToolbar(identifier: "settings")
            window.toolbarStyle = .unified
            window.setContentSize(Theme.Layout.windowDefault)
            window.setFrameAutosaveName("CmdKSettings")
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window,
                                                   queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.controller.settingsWindowClosed() }
            }
        }
        controller.settingsWindowOpened()
        NSApp.activate()
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
