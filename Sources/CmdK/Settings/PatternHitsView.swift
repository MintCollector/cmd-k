import CmdKCore
import SwiftUI

/// Every menu item one pattern hits, grouped by app, with what each hit means there.
struct PatternHitsView: View {
    /// nil while no pattern is selected (or the selected row was deleted).
    let pattern: Pattern?
    let number: Int
    let report: HitReport?
    /// The trigger's display ("⌘K"), for "⌘K runs this".
    let trigger: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Theme.Space.l)
                .padding(.vertical, Theme.Space.s)
            Divider()
            ScrollView {
                content.padding(.horizontal, Theme.Space.m).padding(.vertical, Theme.Space.s)
            }
        }
    }

    @ViewBuilder private var header: some View {
        if let pattern, let report {
            HStack(spacing: Theme.Space.s) {
                Text("#\(number)").font(.callout.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                Text(Self.summary(report, pattern: pattern, trigger: trigger)).font(.callout)
                Spacer()
            }
        } else {
            Text(pattern == nil ? "Select a pattern to see what it hits." : "Checking…")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    static func summary(_ r: HitReport, pattern: Pattern, trigger: String) -> String {
        if r.error != nil { return "Invalid pattern" }
        if pattern.isBlank { return "Every menu item (\(r.hitCount)): type a pattern to narrow it down" }
        if r.hitCount == 0 { return "No hits in any app" }
        let apps = r.apps.count
        var s = "\(r.hitCount) \(r.hitCount == 1 ? "hit" : "hits") in \(apps) \(apps == 1 ? "app" : "apps")"
        if !pattern.enabled { return s + " · pattern is switched off" }
        s += " · \(trigger) runs one in \(r.picksCount) \(r.picksCount == 1 ? "app" : "apps")"
        if r.ambiguousCount > 0 { s += " · ⚠ ambiguous in \(r.ambiguousCount)" }
        return s
    }

    @ViewBuilder private var content: some View {
        if pattern != nil, let report {
            if let error = report.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.Tint.error)
                    .font(.callout)
            } else {
                LazyVStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    ForEach(report.apps, id: \.bundleID) { app in
                        AppHitsHeader(app: app)
                        ForEach(app.hits, id: \.item.path) { HitRow(hit: $0, trigger: trigger) }
                    }
                }
                .font(.callout)
            }
        }
    }
}

private struct AppHitsHeader: View {
    let app: AppHits

    private var ambiguous: Int? {
        if case .ambiguous(let n) = app.hits.first?.mark { return n }
        return nil
    }

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            AppIconView(bundleID: app.bundleID, size: Theme.Icon.inline)
            Text(app.name).fontWeight(.semibold)
            Text("\(app.hits.count)").font(.caption).foregroundStyle(.tertiary)
            Spacer()
            if let n = ambiguous {
                Label("\(n) hits: runs nothing", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.Tint.attention)
                    .help("A pattern must hit exactly one item in an app. Make it more specific, or add a rule for this app.")
            }
        }
        .padding(.horizontal, Theme.Space.s)
        .frame(minHeight: Theme.Height.bar)
        .background(ambiguous != nil ? Theme.Fill.warning : Theme.Fill.subtle,
                    in: Theme.Radius.shape(Theme.Radius.medium))
        .padding(.top, Theme.Space.xs)
    }
}

private struct HitRow: View {
    let hit: PatternHit
    let trigger: String

    var body: some View {
        MenuPathRow(item: hit.item, highlighted: hit.mark == .picks) {
            if !hit.item.enabled { Text("(disabled)").font(.caption).foregroundStyle(.secondary) }
            Spacer(minLength: Theme.Space.s)
            markLabel
        }
    }

    @ViewBuilder private var markLabel: some View {
        switch hit.mark {
        case .picks:
            RunsBadge(trigger: trigger)
        case .beatenBy(let n):
            Text("Beaten by #\(n)").font(.caption).foregroundStyle(.secondary)
                .help("Pattern \(n) is earlier in the list and already sets what the trigger runs in this app")
        case .ownRule:
            Text("App has its own rule").font(.caption).foregroundStyle(.secondary)
                .help("This app has a rule in the Apps section, so patterns aren't used there")
        case .ambiguous, .off, .browsing:
            EmptyView()
        }
    }
}
