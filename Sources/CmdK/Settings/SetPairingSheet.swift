import CmdKCore
import CmdKSystem
import SwiftUI

/// Pick what the trigger does in one app: one of its menu items, a recorded shortcut, or pass through.
struct SetPairingSheet: View {
    @EnvironmentObject var controller: AppController
    let bundleID: String
    let name: String
    var onDone: () -> Void

    @State private var search = ""

    private var items: [MenuItem] {
        _ = controller.cacheVersion
        let all = (controller.cache.entry(for: bundleID)?.tree ?? []).flattened().filter { $0.children.isEmpty }
        guard !search.isEmpty else { return all }
        return all.filter { $0.path.joined(separator: " ").localizedCaseInsensitiveContains(search) }
    }

    private var running: AppIdentity? {
        controller.runningApps.first { $0.bundleID == bundleID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: Theme.Space.m) {
                AppIconView(bundleID: bundleID, size: Theme.Icon.sheet)
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text("What should \(controller.config.trigger.display) do in \(name)?").font(.headline)
                    if let current = controller.config.entries[bundleID] {
                        Text("Now: " + AppController.describe(current.entry, trigger: controller.config.trigger)
                             + (current.builtIn ? " (built-in)" : ""))
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            Text("Pick a menu item. Cmd-K uses the item's own shortcut, so it keeps working if you change it in \(name).")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SearchField(text: $search, prompt: "Search menu items")
            if controller.cache.entry(for: bundleID) == nil {
                HStack {
                    Text(running == nil ? "Open \(name) to list its menu items." : "Menus not read yet.")
                        .foregroundStyle(.secondary)
                    if let app = running {
                        Button("Read Menus") { Task { await controller.refresh(app, force: true) } }
                    }
                }
            }
            List(items, id: \.path) { item in
                Button {
                    controller.setEntry(bundleID, .menuPath(item.path))
                    onDone()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                            Text(item.title)
                            Text(item.path.dropLast().joined(separator: " › ")).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let s = item.shortcut {
                            Text(s.display).foregroundStyle(.secondary)
                                .frame(minWidth: Theme.Layout.shortcutColumn, alignment: .trailing)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(item.enabled ? Color.primary : Color.secondary)
            }
            .listStyle(.inset)
            .alternatingRowBackgrounds(.disabled)
            .frame(minHeight: Theme.Layout.sheetListMin)
            Divider()
            HStack {
                Text("Or").foregroundStyle(.secondary)
                ShortcutRecorder(current: nil) { s in
                    controller.setEntry(bundleID, .shortcut(s))
                    onDone()
                }
                .help("Record a shortcut to send instead")
                Button("Use Its Own \(controller.config.trigger.display)") {
                    controller.setEntry(bundleID, .passThrough)
                    onDone()
                }
                if controller.user.entries[bundleID] != nil {
                    Button(Defaults.entries[bundleID] == nil ? "Remove My Rule" : "Back to Built-in") {
                        controller.setEntry(bundleID, nil)
                        onDone()
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { onDone() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(Theme.Space.xl)
        .frame(width: Theme.Layout.sheet.width, height: Theme.Layout.sheet.height)
    }
}
