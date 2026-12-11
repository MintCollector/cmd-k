import CmdKCore
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case apps, patterns, inspector, general
    var id: Self { self }

    var title: String {
        switch self {
        case .apps: return "Apps"
        case .patterns: return "Patterns"
        case .inspector: return "Inspector"
        case .general: return "General"
        }
    }

    var symbol: String {
        switch self {
        case .apps: return "square.grid.2x2.fill"
        case .patterns: return "text.magnifyingglass"
        case .inspector: return "scope"
        case .general: return "gearshape.fill"
        }
    }

    var tint: Color {
        switch self {
        case .apps: return Theme.Tint.apps
        case .patterns: return Theme.Tint.patterns
        case .inspector: return Theme.Tint.inspector
        case .general: return Theme.Tint.off
        }
    }
}

/// Sidebar window, laid out like System Settings.
struct SettingsView: View {
    @EnvironmentObject var controller: AppController
    @State private var section: SettingsSection?

    init(section: SettingsSection = .apps) { _section = State(initialValue: section) }

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $section) { s in
                HStack(spacing: Theme.Space.m) {
                    Image(systemName: s.symbol)
                        .font(Theme.Font.sidebarSymbol)
                        .foregroundStyle(Theme.Tint.onTint)
                        .frame(width: Theme.Icon.list, height: Theme.Icon.list)
                        .background(s.tint.gradient, in: Theme.Radius.shape(Theme.Radius.medium))
                    Text(s.title).font(Theme.Font.sidebarItem)
                }
                .padding(.vertical, Theme.Space.xs)
                .accessibilityElement(children: .combine)
                .tag(s)
            }
            .environment(\.sidebarRowSize, .large)
            .safeAreaInset(edge: .top) { brandHeader }
            .safeAreaInset(edge: .bottom) { statusFooter }
            .navigationSplitViewColumnWidth(min: Theme.Layout.sidebarMin, ideal: Theme.Layout.sidebarIdeal,
                                            max: Theme.Layout.sidebarMax)
        } detail: {
            // GeometryReader pins each pane to the column's size, so a pane's content (a long list)
            // can never stretch the window past the screen.
            GeometryReader { geo in
                VStack(spacing: 0) {
                    if let error = controller.loadError { brokenFileBanner(error) }
                    switch section ?? .apps {
                    case .apps: AppsPane()
                    case .patterns: PatternsPane()
                    case .inspector: InspectorPane()
                    case .general: GeneralPane()
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            }
            .navigationTitle((section ?? .apps).title)
        }
        .frame(minWidth: Theme.Layout.windowMin.width, minHeight: Theme.Layout.windowMin.height)
        .sheet(item: Binding(
            get: { controller.pairingTarget.map { PairingTarget(bundleID: $0.bundleID, name: $0.name) } },
            set: { if $0 == nil { controller.pairingTarget = nil } })) { target in
            SetPairingSheet(bundleID: target.bundleID, name: target.name) { controller.pairingTarget = nil }
                .environmentObject(controller)
        }
    }

    /// The app's mark at the top of the sidebar: its icon and name.
    private var brandHeader: some View {
        HStack(spacing: Theme.Space.s) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().interpolation(.high)
                .frame(width: Theme.Icon.brand, height: Theme.Icon.brand)
            Text("Cmd-K").font(Theme.Font.brand)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, Theme.Space.s)
        .accessibilityHidden(true)
    }

    /// The trigger's state, always in view.
    private var statusFooter: some View {
        let status = controller.status
        return Button { section = .general } label: {
            HStack(spacing: Theme.Space.s) {
                StatusDot(color: status.tint)
                Text(status.message(trigger: controller.config.trigger))
                    .font(.callout).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.s)
            .background(Theme.Fill.control, in: Theme.Radius.shape(Theme.Radius.medium))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Open General settings")
        .padding(Theme.Space.s)
    }

    private func brokenFileBanner(_ error: String) -> some View {
        HStack(spacing: Theme.Space.m) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.Tint.attention)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text("Your settings file can't be read, so changes aren't saved.").fontWeight(.medium)
                Text(error).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Replace File") { controller.replaceBrokenFile() }
                .help("Moves the old file aside as config.json.broken-<date> and starts from defaults")
        }
        .padding(Theme.Space.m)
        .background(Theme.Fill.warning)
    }
}
