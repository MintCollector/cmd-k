// Debug CLI: prints how every open app flows through the layers.
//   cmdk-dump          one line per app
//   cmdk-dump --tree   plus each app's full menu tree, pattern hits marked [#n], the winner ★
import ApplicationServices
import CmdKCore
import CmdKSystem
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)

guard AXIsProcessTrusted() else {
    print("No Accessibility permission for this terminal. Grant it in System Settings › Privacy & Security › Accessibility.")
    exit(2)
}

ActionRunner.setGlobalAXTimeout()
let showTree = CommandLine.arguments.contains("--tree")
let store = ConfigStore(fileURL: ConfigStore.defaultURL)
store.load()
if let err = store.loadError { print("config: \(err)") }
let config = store.effective
let cache = MenuCache(reader: AXMenuReader(), patterns: config.patterns, easy: config.easyMatching, fileURL: nil)
let apps = AppIdentity.running()
for app in apps { await cache.refreshIfStale(app) }

func printTree(_ items: [MenuItem], hits: [[String]: Int], winner: [String]?, depth: Int) {
    for item in items {
        var line = String(repeating: "  ", count: depth) + item.title
        if let s = item.shortcut { line += "  \(s.display)" }
        if !item.enabled { line += "  (disabled)" }
        if let n = hits[item.path] { line += "  [#\(n + 1)]" }
        if item.path == winner { line += "  ★" }
        print(line)
        printTree(item.children, hits: hits, winner: winner, depth: depth + 1)
    }
}

for row in FlowModel.rows(apps: apps, config: config, cache: cache) {
    let stats = row.itemCount.map { "\($0) items, \(String(format: "%.0f", row.readMilliseconds ?? 0))ms" } ?? "not read"
    print("\(row.app.name) [\(row.app.bundleID)] \(stats): \(row.reason)\(row.error.map { "  ERROR: \($0)" } ?? "")")
    if showTree, let entry = cache.entry(for: row.app.bundleID) {
        var winner: [String]?
        if case .found(let m) = entry.lookup { winner = m.item.path }
        printTree(entry.tree, hits: PatternMatcher.firstMatchingPattern(by: entry.tree, patterns: config.patterns, easy: config.easyMatching), winner: winner, depth: 1)
    }
}
