import Testing
@testable import CmdKCore

// Final review I1: the Settings window is kept, not released, so closing it fires no onDisappear and
// reopening fires no onAppear. Polling follows the window too.
@Test func pollingStopsWhenSettingsCloses() {
    var p = InspectorPolling()
    p.windowOpened(); p.appear()
    #expect(p.isActive)
    p.windowClosed()
    #expect(!p.isActive)
}

@Test func pollingResumesWhenSettingsReopensOnTheInspector() {
    var p = InspectorPolling()
    p.windowOpened(); p.appear(); p.windowClosed()
    p.windowOpened()
    #expect(p.isActive)
}

@Test func pollingStopsWhenThePaneGoes() {
    var p = InspectorPolling()
    p.windowOpened(); p.appear(); p.disappear()
    #expect(!p.isActive)
    p.disappear()
    #expect(!p.isActive)
}

@Test func pollingNeedsThePane() {
    var p = InspectorPolling()
    p.windowOpened()
    #expect(!p.isActive)
}
