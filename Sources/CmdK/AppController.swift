import AppKit
import ApplicationServices
import CmdKCore
import CmdKSystem
import Combine
import ServiceManagement
import os

/// Wires the event tap to the gate, the resolver and the runner, and owns config and the menu cache.
@MainActor
final class AppController: ObservableObject {
    let store = ConfigStore(fileURL: ConfigStore.defaultURL)
    let cache: MenuCache
    let runner = ActionRunner()
    private let keys: KeyHandler
    private var tap: EventTap?
    private var retryTimer: Timer?
    private var permissionTimer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var patternSave: DispatchWorkItem?
    private let ownPid = ProcessInfo.processInfo.processIdentifier

    @Published private(set) var config: EffectiveConfig
    @Published private(set) var user: UserConfig
    @Published private(set) var tapHealthy = false
    @Published private(set) var hasPermission = false
    /// The app holding Secure Input (nil name when unknown), checked every 2s.
    @Published private(set) var secureInput: (on: Bool, app: String?) = (false, nil)
    /// Pausing lets the trigger through everywhere. Kept across restarts.
    @Published var paused = UserDefaults.standard.bool(forKey: "paused") {
        didSet {
            UserDefaults.standard.set(paused, forKey: "paused")
            keys.setPaused(paused)
        }
    }
    /// The last app in front that isn't CmdK, for the menu when CmdK's own window is in front.
    private(set) var lastOtherApp: AppIdentity?

    var status: CmdKStatus {
        CmdKStatus(hasPermission: hasPermission, tapRunning: tapHealthy, secureInputApp: secureInput.app,
                   paused: paused, secureInputOn: secureInput.on)
    }
    @Published private(set) var loadError: String?
    @Published var saveError: String?
    /// Bumped whenever cached menus change, so the Flow view recomputes.
    @Published private(set) var cacheVersion = 0
    /// Regular apps that are running, kept up to date from workspace notifications.
    @Published private(set) var runningApps: [AppIdentity] = []
    /// The pattern list as edited in the Patterns tab; saved shortly after typing stops.
    @Published var patternsDraft: [Pattern]
    /// The app "Set ⌘K for…" was chosen for; the settings window shows the pairing sheet for it.
    @Published var pairingTarget: AppIdentity?
    /// The last press of the trigger that CmdK handled: what it did and how long the live checks took.
    @Published private(set) var lastTrigger: TriggerRecord?
    /// What the Inspector shows, read every 0.5s while it is on screen.
    @Published private(set) var inspector: InspectorReading?
    private var inspectTimer: Timer?
    private var polling = InspectorPolling()
    private var inspectInFlight = false
    private var lastMenuRead = Date.distantPast
    private let inspectQueue = DispatchQueue(label: "cmdk.inspector", qos: .userInitiated)
    nonisolated private static let log = Logger(subsystem: "CmdK", category: "trigger")

    init() {
        store.load()
        config = store.effective
        user = store.user
        loadError = store.loadError
        patternsDraft = store.effective.patterns
        let cache = MenuCache(reader: AXMenuReader(), patterns: store.effective.patterns, easy: store.effective.easyMatching,
                              fileURL: MenuCache.defaultURL,
                              textDirectory: MenuCache.defaultTextDirectory)
        self.cache = cache
        let runner = runner
        var showFallThrough: (Decision, String) -> Void = { _, _ in }
        let record = TriggerRelay()
        keys = KeyHandler(cache: cache, config: store.effective, run: { action, pid, trigger in
            runner.run(action, pid: pid, trigger: trigger) { verdict, ms in
                record.send(TriggerRecord(at: Date(), pid: pid, action: action, verdict: verdict, checkMilliseconds: ms))
            }
        }, fellThrough: { decision, bundleID in showFallThrough(decision, bundleID) })
        keys.setPaused(paused)
        record.send = { [weak self] r in
            Self.log.debug("trigger checked in \(r.checkMilliseconds, format: .fixed(precision: 3)) ms: \(String(describing: r.verdict), privacy: .public)")
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.lastTrigger = Self.named(r) } }
        }
        showFallThrough = { [weak self] decision, bundleID in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.fellThrough(decision, bundleID: bundleID) }
            }
        }
    }

    /// The trigger passed through with no palette: say so, and how to set one.
    private func fellThrough(_ decision: Decision, bundleID: String) {
        guard config.showFallThroughToast else { return }
        let name = Self.displayName(for: bundleID)
        let key = config.trigger.display
        let title = decision.layer == .notReadYet
            ? "Cmd-K hasn't read \(name)'s menus yet"
            : "No \(key) palette for \(name)"
        Toast.shared.show(title: title, detail: "\(key) passed through · set one from the ⌘ menu")
    }

    func start() {
        ActionRunner.setGlobalAXTimeout()
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        hasPermission = AXIsProcessTrustedWithOptions(options)

        let keys = keys
        let tap = EventTap(handler: { keys.handle($0) }, onDisabled: { keys.reset() })
        tap.onHealthChange = { [weak self] healthy in
            MainActor.assumeIsolated { self?.tapHealthy = healthy }
        }
        self.tap = tap
        startTapOrRetry()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pollStatus() }
        }
        pollStatus()

        setFrontApp(NSWorkspace.shared.frontmostApplication)
        runningApps = AppIdentity.running()
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let running = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                guard let self else { return }
                self.setFrontApp(running)
                if let running, let app = AppIdentity(running) { Task { await self.refresh(app, retryAfter: .seconds(2)) } }
            }
        })
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.runningApps = AppIdentity.running() }
            })
        }
        cache.fillMissingNames { Self.displayName(for: $0) }
        cache.writeAllText()
        Task { for app in AppIdentity.running() { await refresh(app) } }
    }

    private func pollStatus() {
        tap?.reenable()
        let permitted = AXIsProcessTrusted()
        if permitted != hasPermission { hasPermission = permitted }
        let secure = SecureInput.current()
        if secure.on != secureInput.on || secure.app != secureInput.app { secureInput = secure }
    }

    /// The front app for the menu: the real front app, or the last other one when CmdK is in front.
    func menuTargetApp() -> AppIdentity? {
        if let front = NSWorkspace.shared.frontmostApplication, front.processIdentifier != ownPid {
            return AppIdentity(front)
        }
        let alive = lastOtherApp.map { NSRunningApplication(processIdentifier: $0.pid) != nil } ?? false
        return InspectorTarget.pick(front: nil, last: lastOtherApp, lastAlive: alive)
    }

    /// Fills in the app names while the apps still run.
    private static func named(_ r: TriggerRecord) -> TriggerRecord {
        var r = r
        r.appName = NSRunningApplication(processIdentifier: r.pid)?.localizedName
        if case .resend(.keyboardElsewhere(let pid)) = r.verdict {
            r.keyboardName = NSRunningApplication(processIdentifier: pid)?.localizedName
        }
        return r
    }

    // MARK: Inspector

    /// The Inspector pane appeared; reads run while it shows and the Settings window is open.
    /// The timer runs whichever window is key, so it keeps reading while another app's panel is up.
    func startInspecting() { updatePolling { $0.appear() } }
    func stopInspecting() { updatePolling { $0.disappear() } }
    /// The Settings window is kept when closed: the pane gets no disappear, so the window reports in.
    func settingsWindowOpened() { updatePolling { $0.windowOpened() } }
    func settingsWindowClosed() { updatePolling { $0.windowClosed() } }

    private func updatePolling(_ change: (inout InspectorPolling) -> Void) {
        change(&polling)
        #if DEBUG
        if inspectorFrozen { return }
        #endif
        if polling.isActive, inspectTimer == nil {
            let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.inspectNow() }
            }
            RunLoop.main.add(timer, forMode: .common)
            inspectTimer = timer
            inspectNow()
        } else if !polling.isActive {
            inspectTimer?.invalidate()
            inspectTimer = nil
        }
    }

    #if DEBUG
    private var inspectorFrozen = false
    /// Snapshots: show this reading and record, and never read live.
    func freezeInspector(_ reading: InspectorReading, last: TriggerRecord?) {
        inspectorFrozen = true
        inspector = reading
        lastTrigger = last
    }
    #endif

    /// One read, off the main thread. Focus every tick; the whole menu bar only every 2s or when the
    /// app changes, so a large menu isn't walked twice a second.
    private func inspectNow() {
        guard !inspectInFlight else { return }
        guard let target = menuTargetApp() else {
            inspector = InspectorReading(readAt: Date())
            return
        }
        let menus = Date().timeIntervalSince(lastMenuRead) >= 2
        if menus { lastMenuRead = Date() }
        inspectInFlight = true
        let (config, cache, previous) = (config, cache, inspector)
        inspectQueue.async { [weak self] in
            let reading = InspectorProbe.read(front: target, config: config, cache: cache, includeMenus: menus, previous: previous)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.inspector = reading
                    self?.inspectInFlight = false
                }
            }
        }
    }

    /// The readable menus file for an app, if CmdK has written one.
    func menusFile(for app: AppIdentity) -> URL? {
        guard let entry = cache.entry(for: app.bundleID) else { return nil }
        let url = MenuCache.defaultTextDirectory.appendingPathComponent(
            MenuText.fileName(name: entry.name ?? app.name, bundleID: app.bundleID))
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// The key handler's view of the front app. CmdK's own windows never get the trigger handled.
    private func setFrontApp(_ app: NSRunningApplication?) {
        guard let app, app.processIdentifier != ownPid else {
            keys.setFrontApp(pid: nil, bundleID: nil)
            return
        }
        keys.setFrontApp(pid: app.processIdentifier, bundleID: app.bundleIdentifier)
        if let identity = AppIdentity(app) { lastOtherApp = identity }
    }

    /// From the menu: try to start or re-enable the key listener now.
    func retryTap() {
        tap?.reenable()
        startTapOrRetry()
    }

    private func startTapOrRetry() {
        if tap?.start() == true {
            hasPermission = AXIsProcessTrusted()
            retryTimer?.invalidate()
            retryTimer = nil
            return
        }
        guard retryTimer == nil else { return }
        retryTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.hasPermission = AXIsProcessTrusted()
                self?.startTapOrRetry()
            }
        }
    }

    /// `retryAfter`: see `MenuCache.refreshIfStale`; on activation, the menu bar may still be half-built.
    func refresh(_ app: AppIdentity, force: Bool = false, retryAfter: Duration? = nil) async {
        if force { await cache.forceRefresh(app) } else { await cache.refreshIfStale(app, retryAfter: retryAfter) }
        cacheVersion += 1
    }

    // MARK: Settings

    /// Applies a change to the file on disk (re-read first, so hand edits survive).
    /// Refused while the file doesn't parse; the banner offers to replace it.
    func change(_ edit: (inout UserConfig) -> Void) {
        do {
            try store.update(edit)
            saveError = nil
        } catch let broken as ConfigStore.BrokenFile {
            loadError = broken.description
            return
        } catch {
            saveError = "Couldn't save settings: \(error.localizedDescription)"
            return
        }
        applyStore()
    }

    /// Moves the unreadable config.json aside and starts from defaults.
    func replaceBrokenFile() {
        do {
            let backup = try store.replaceBrokenFile(with: UserConfig())
            saveError = "Old file kept at \(backup.path)"
        } catch {
            saveError = "Couldn't replace the file: \(error.localizedDescription)"
            return
        }
        applyStore()
    }

    private func applyStore() {
        user = store.user
        config = store.effective
        loadError = store.loadError
        patternsDraft = config.patterns
        keys.update(config: config)
        cache.setPatterns(config.patterns, easy: config.easyMatching)
        cacheVersion += 1
    }

    /// Edits from the Patterns tab: shown at once, saved 300ms after the last change.
    func editPatterns(_ edit: (inout [Pattern]) -> Void) {
        edit(&patternsDraft)
        patternSave?.cancel()
        let draft = patternsDraft
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.change { $0.patterns = draft } }
        }
        patternSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    func decision(for app: AppIdentity) -> Decision {
        Resolver.decide(bundleID: app.bundleID, config: config, cache: cache.entry(for: app.bundleID))
    }

    /// Brings the app forward, then does exactly what the trigger would do there.
    func test(app: AppIdentity) {
        NSRunningApplication(processIdentifier: app.pid)?.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [self] in
            let d = decision(for: app)
            if d.swallows {
                // The keyboard may not have followed activate() yet: it isn't checked here.
                runner.run(d.action, pid: app.pid, trigger: config.trigger, checkKeyboard: false) { [weak self] verdict, ms in
                    let r = TriggerRecord(at: Date(), pid: app.pid, action: d.action, verdict: verdict, checkMilliseconds: ms)
                    DispatchQueue.main.async { MainActor.assumeIsolated { self?.lastTrigger = Self.named(r) } }
                }
            } else {
                ActionRunner.post(config.trigger)
            }
        }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                saveError = nil
            } catch {
                saveError = "Couldn't change launch at login: \(error.localizedDescription)"
            }
            objectWillChange.send()
        }
    }

    func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

extension AppController {
    /// Saves the user's entry for an app; nil removes their override (a built-in, if any, comes back).
    func setEntry(_ bundleID: String, _ entry: Entry?) {
        change { $0.entries[bundleID] = entry }
    }

    /// On is the default, so it is stored as nil to keep config.json minimal.
    func setEasyMatching(_ on: Bool) {
        change { $0.easyMatching = on ? nil : false }
    }

    /// nil resets to the default pattern list.
    func setPatterns(_ patterns: [Pattern]?) {
        patternSave?.cancel()
        change { $0.patterns = patterns }
    }

    private static var nameCache: [String: String] = [:]

    /// Memoized: LaunchServices lookups are too slow to repeat on every render.
    static func displayName(for bundleID: String) -> String {
        if let cached = nameCache[bundleID] { return cached }
        let name = lookUpName(bundleID)
        nameCache[bundleID] = name
        return name
    }

    private static func lookUpName(_ bundleID: String) -> String {
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first,
           let name = running.localizedName { return name }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
    }

    static func describe(_ entry: Entry, trigger: Shortcut) -> String {
        switch entry {
        case .menuPath(let p): return "Menu: " + p.joined(separator: " › ")
        case .shortcut(let s): return "Shortcut: " + s.display
        case .passThrough: return "Pass \(trigger.display) through"
        }
    }
}

/// Hands a finished trigger from the runner's queue to the controller. Set once in init, before the
/// key listener starts, then only read.
private final class TriggerRelay: @unchecked Sendable {
    var send: (TriggerRecord) -> Void = { _ in }
}

/// SwiftUI also exports a `Pattern`; ours wins inside the app target.
typealias Pattern = CmdKCore.Pattern
