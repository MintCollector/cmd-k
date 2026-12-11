import Foundation
import os

/// What runs inside the event tap: the gate plus the resolver, deciding from a snapshot of config
/// and the front app that the main thread keeps up to date. Never touches AppKit or Accessibility.
public final class KeyHandler: @unchecked Sendable {
    private struct Snapshot {
        var config: EffectiveConfig
        var frontPid: Int32?
        var frontBundleID: String?
        var paused = false
    }

    private let snapshot: OSAllocatedUnfairLock<Snapshot>
    private let gate: TriggerGate // only touched from the tap's thread
    private let cache: MenuCache
    private let run: (Action, Int32, Shortcut) -> Void
    private let fellThrough: (Decision, String) -> Void

    /// `fellThrough` is called (on the tap's thread) when the trigger passes through unplanned,
    /// with the decision and the front app's bundle ID.
    public init(cache: MenuCache, config: EffectiveConfig, run: @escaping (Action, Int32, Shortcut) -> Void,
                fellThrough: @escaping (Decision, String) -> Void = { _, _ in }) {
        self.cache = cache
        self.run = run
        self.fellThrough = fellThrough
        gate = TriggerGate(trigger: config.trigger)
        snapshot = OSAllocatedUnfairLock(initialState: Snapshot(config: config))
    }

    public func update(config: EffectiveConfig) {
        snapshot.withLock { $0.config = config }
    }

    /// nil when no other app should get the trigger handled (e.g. CmdK's own window is in front).
    public func setFrontApp(pid: Int32?, bundleID: String?) {
        snapshot.withLock {
            $0.frontPid = pid
            $0.frontBundleID = bundleID
        }
    }

    /// While paused, the trigger always reaches the app untouched.
    public func setPaused(_ paused: Bool) {
        snapshot.withLock { $0.paused = paused }
    }

    /// Call on the tap's thread after the tap was disabled: key-ups may have been missed.
    public func reset() { gate.reset() }

    public func handle(_ e: KeyEventInfo) -> Bool {
        let s = snapshot.withLock { $0 }
        gate.trigger = s.config.trigger
        return gate.handle(e) {
            guard !s.paused, let pid = s.frontPid, let id = s.frontBundleID else { return false }
            let d = Resolver.decide(bundleID: id, config: s.config, cache: cache.entry(for: id))
            if d.swallows { run(d.action, pid, s.config.trigger) }
            if d.notifiesFallThrough { fellThrough(d, id) }
            return d.swallows
        }
    }
}
