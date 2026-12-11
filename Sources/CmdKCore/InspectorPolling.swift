/// When the Inspector reads live: its pane is shown and the Settings window is open. The window is
/// kept (not released) when closed, so the pane gets no disappear on close and no appear on reopen.
public struct InspectorPolling: Equatable, Sendable {
    public private(set) var viewers = 0
    public private(set) var windowOpen = false

    public init() {}

    public var isActive: Bool { viewers > 0 && windowOpen }

    public mutating func appear() { viewers += 1 }
    public mutating func disappear() { viewers = max(0, viewers - 1) }
    public mutating func windowOpened() { windowOpen = true }
    public mutating func windowClosed() { windowOpen = false }
}
