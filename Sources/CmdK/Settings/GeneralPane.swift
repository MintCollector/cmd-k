import AppKit
import CmdKCore
import SwiftUI

struct GeneralPane: View {
    @EnvironmentObject var controller: AppController

    var body: some View {
        let key = controller.config.trigger.display
        VStack(spacing: 0) {
        PaneHeader(text: "Whether \(key) is working, which key it is, and how Cmd-K starts.")
        Form {
            Section {
                LabeledContent {
                    statusBadge
                } label: {
                    Text(controller.status.message(trigger: controller.config.trigger))
                }
                if controller.status == .needsPermission {
                    Button("Open Accessibility Settings…") { controller.openAccessibilitySettings() }
                }
                Toggle("Pause \(key)", isOn: $controller.paused)
            } footer: {
                if case .secureInput = controller.status {
                    Text("macOS hides every key from Cmd-K while Secure Input is on. Leave the password field, or turn off Secure Keyboard Entry in the app's menu.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Shortcut") {
                LabeledContent("Trigger key") {
                    ShortcutRecorder(current: controller.config.trigger, requireModifier: true) { shortcut in
                        controller.change { $0.trigger = shortcut == .cmdK ? nil : shortcut }
                    }
                }
                Toggle(isOn: Binding(
                    get: { controller.config.showFallThroughToast },
                    set: { value in controller.change { $0.showFallThroughToast = value ? nil : false } })) {
                    Text("Show a notice when an app has no palette")
                    Text("\(key) still reaches the app.")
                }
            }

            Section("Startup") {
                Toggle("Open at login", isOn: Binding(get: { controller.launchAtLogin },
                                                      set: { controller.launchAtLogin = $0 }))
                LabeledContent("Accessibility") {
                    if controller.hasPermission {
                        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.Tint.ok)
                    } else {
                        Button("Allow…") { controller.openAccessibilitySettings() }
                    }
                }
            }

            Section("Files") {
                LabeledContent("Settings file") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([ConfigStore.defaultURL]) }
                }
                LabeledContent("Menus of every app, as text") {
                    Button("Open Folder") {
                        try? FileManager.default.createDirectory(at: MenuCache.defaultTextDirectory, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(MenuCache.defaultTextDirectory)
                    }
                }
            }

            if let error = controller.saveError {
                Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(Theme.Tint.error) }
            }
        }
        .formStyle(.grouped)
        }
    }

    private var statusBadge: some View {
        let status = controller.status
        let symbol = status.isOK ? "checkmark.circle.fill"
            : status == .paused ? "pause.circle.fill" : "exclamationmark.triangle.fill"
        return Image(systemName: symbol)
            .foregroundStyle(status.tint)
            .font(.title3)
    }
}
