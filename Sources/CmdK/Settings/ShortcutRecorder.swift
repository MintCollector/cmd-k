import AppKit
import CmdKCore
import SwiftUI

/// Records one key press with its modifiers. Esc cancels.
struct ShortcutRecorder: View {
    var current: Shortcut?
    /// When true, the shortcut must use ⌘, ⌃ or ⌥, so it can't swallow plain typing.
    var requireModifier = false
    var onRecord: (Shortcut) -> Void

    @State private var recording = false
    @State private var monitor: Any?
    @State private var hint: String?

    var body: some View {
        HStack {
            Button {
                recording ? stop() : start()
            } label: {
                if recording {
                    Text("Press keys…").frame(minWidth: Theme.Layout.recorderMin)
                } else if let current {
                    ShortcutKeys(shortcut: current, tone: .brand).frame(minWidth: Theme.Layout.recorderMin)
                } else {
                    Text("Record Shortcut")
                }
            }
            .help(recording ? "Press the new shortcut, or Esc to cancel" : "Click, then press a shortcut")
            if let hint { Text(hint).foregroundStyle(.secondary).font(.caption) }
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        hint = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil } // Esc
            let mods = Modifiers(rawCGFlags: UInt64(event.modifierFlags.rawValue))
            if requireModifier && mods.isDisjoint(with: [.command, .control, .option]) {
                hint = "Use ⌘, ⌃ or ⌥"
                return nil
            }
            onRecord(Shortcut(keyCode: event.keyCode, modifiers: mods))
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
