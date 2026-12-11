import CmdKCore
import SwiftUI

/// The ordered list used for apps with no rule. Top wins.
struct PatternsPane: View {
    @EnvironmentObject var controller: AppController
    @State private var selection: Int?
    /// Typing in a row selects it, so the hits panel follows what's being edited.
    @FocusState private var focusedRow: Int?
    /// One report per pattern, for the inputs in `reportsKey`.
    @State private var reports: [HitReport] = []
    @State private var reportsFor: ReportsKey?

    private var patterns: [Pattern] { controller.patternsDraft }

    /// Everything the hit reports depend on: a change recomputes them.
    struct ReportsKey: Hashable {
        var patterns: [Pattern]
        var easy: Bool
        var cacheVersion: Int
        var ruleIDs: Set<String>
    }

    private var reportsKey: ReportsKey {
        ReportsKey(patterns: patterns, easy: controller.config.easyMatching, cacheVersion: controller.cacheVersion,
                   ruleIDs: Set(controller.config.entries.keys))
    }

    /// Matching runs off the main thread, so typing stays smooth with many apps cached. A newer
    /// keystroke cancels the older run, which stops between apps.
    private func computeReports(_ key: ReportsKey) async {
        let entries = controller.cache.allEntries()
        let work = Task.detached(priority: .userInitiated) {
            PatternMatcher.allHits(patterns: key.patterns, easy: key.easy, entries: entries,
                                   hasRule: { key.ruleIDs.contains($0) })
        }
        let result = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        guard !Task.isCancelled else { return }
        reports = result
        reportsFor = key
    }

    /// The latest report for a row. While a newer one is computed the previous one stays up, so the
    /// panel and counts don't blank out between keystrokes.
    private func report(_ index: Int) -> HitReport? {
        guard reportsFor?.patterns.count == patterns.count, reports.indices.contains(index) else { return nil }
        return reports[index]
    }

    /// Index-based edits are bounds-checked: a late commit from a deleted row must not crash.
    private func update(at index: Int? = nil, _ change: @escaping (inout [Pattern]) -> Void) {
        controller.editPatterns { list in
            if let index, !list.indices.contains(index) { return }
            change(&list)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(text: "In apps without a rule, the first pattern that hits exactly one menu item wins. Drag to reorder.") {
                Toggle("Easy matching", isOn: Binding(
                    get: { controller.config.easyMatching },
                    set: { controller.setEasyMatching($0) }))
                    .toggleStyle(.switch).controlSize(.small)
                    .fixedSize()
                    .help("On: case is ignored. Off: plain regex, so case matters; use ^ and $ to anchor, (?i) to ignore case. The built-in patterns are lowercase and stop hitting when it is off.")
            }
            VSplitView {
                List(selection: $selection) {
                    ForEach(Array(patterns.enumerated()), id: \.offset) { index, pattern in
                        HStack(spacing: Theme.Space.m) {
                            Text("\(index + 1)")
                                .font(.callout.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: Theme.Layout.numberColumn, alignment: .trailing)
                            TextField("Regular expression", text: Binding(
                                get: { pattern.regex },
                                set: { value in update(at: index) { $0[index].regex = value } }))
                                .textFieldStyle(.plain)
                                .font(.system(.body, design: .monospaced))
                                .focused($focusedRow, equals: index)
                                .foregroundStyle(pattern.validationError != nil ? Theme.Tint.error
                                                 : pattern.enabled ? Color.primary : Color.secondary)
                            if let error = pattern.validationError {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.Tint.error).help(error)
                            } else if let r = report(index), !pattern.isBlank {
                                RowSummary(report: r, enabled: pattern.enabled)
                            }
                            Toggle("On", isOn: Binding(
                                get: { pattern.enabled },
                                set: { value in update(at: index) { $0[index].enabled = value } }))
                                .toggleStyle(.switch).controlSize(.mini).labelsHidden()
                        }
                        .padding(.vertical, Theme.Space.xs)
                        .tag(index)
                    }
                    .onMove { from, to in update { $0.move(fromOffsets: from, toOffset: to) } }
                }
                .listStyle(.inset)
                .alternatingRowBackgrounds(.disabled)
                .frame(minHeight: Theme.Layout.patternListMin, maxHeight: .infinity)

                PatternHitsView(pattern: selection.flatMap { patterns.indices.contains($0) ? patterns[$0] : nil },
                                number: (selection ?? 0) + 1,
                                report: selection.flatMap { report($0) },
                                trigger: controller.config.trigger.display)
                    .frame(minHeight: Theme.Layout.hitsMin, maxHeight: .infinity)
            }
            .task(id: reportsKey) { await computeReports(reportsKey) }
            .onChange(of: focusedRow) { _, row in if let row { selection = row } }

            PaneFooter {
                Button {
                    update { $0.append(Pattern(regex: "")) }
                    selection = patterns.count - 1  // the new row: its hits panel lists every menu item
                } label: { Label("Add Pattern", systemImage: "plus") }
                Button {
                    if let i = selection { update(at: i) { $0.remove(at: i) }; selection = nil }
                } label: { Label("Remove", systemImage: "minus") }
                    .disabled(selection == nil)
                    .help("Select a pattern first")
                Spacer()
                Button("Restore Defaults") { controller.setPatterns(nil) }
                    .disabled(controller.user.patterns == nil)
            }
        }
    }
}

/// "12 hits · runs in 2", with an orange warning when the pattern is ambiguous somewhere.
private struct RowSummary: View {
    let report: HitReport
    let enabled: Bool

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if report.ambiguousCount > 0 {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.Tint.attention)
                    .help("Hits several items in " + ambiguousApps + ", so it runs nothing there")
            }
            Text(text).font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
    }

    private var text: String {
        let hits = "\(report.hitCount) \(report.hitCount == 1 ? "hit" : "hits")"
        return enabled ? "\(hits) · runs in \(report.picksCount)" : hits
    }

    private var ambiguousApps: String {
        report.apps.filter { if case .ambiguous = $0.hits.first?.mark { return true }; return false }
            .map(\.name).joined(separator: ", ")
    }
}
