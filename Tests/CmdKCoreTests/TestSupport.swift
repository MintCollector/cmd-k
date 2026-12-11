import Foundation
@testable import CmdKCore

func tmp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("cmdk-tests-\(UUID().uuidString)")
        .appendingPathComponent(name)
}

func write(_ text: String, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try text.write(to: url, atomically: true, encoding: .utf8)
}

struct ItemSpec { var path: [String]; var enabled = true; var shortcut: Shortcut? = nil }

func spec(_ path: [String], enabled: Bool = true, shortcut: Shortcut? = nil) -> ItemSpec {
    ItemSpec(path: path, enabled: enabled, shortcut: shortcut)
}

func leaf(_ path: [String], enabled: Bool = true, shortcut: Shortcut? = nil) -> MenuItem {
    MenuItem(title: path.last!, path: path, shortcut: shortcut, enabled: enabled, children: [])
}

func tree(_ paths: [String]...) -> [MenuItem] { tree(specs: paths.map { spec($0) }) }
func tree(_ specs: ItemSpec...) -> [MenuItem] { tree(specs: specs) }

/// Builds a menu tree; shared path prefixes become one submenu, in first-seen order.
func tree(specs: [ItemSpec]) -> [MenuItem] {
    func insert(_ s: ItemSpec, depth: Int, into items: inout [MenuItem]) {
        let title = s.path[depth]
        let path = Array(s.path[...depth])
        if depth == s.path.count - 1 {
            items.append(leaf(path, enabled: s.enabled, shortcut: s.shortcut))
            return
        }
        if let i = items.firstIndex(where: { $0.title == title && !$0.children.isEmpty }) {
            insert(s, depth: depth + 1, into: &items[i].children)
        } else {
            var parent = MenuItem(title: title, path: path, shortcut: nil, enabled: true, children: [])
            insert(s, depth: depth + 1, into: &parent.children)
            items.append(parent)
        }
    }
    var root: [MenuItem] = []
    for s in specs { insert(s, depth: 0, into: &root) }
    return root
}

func cfg(trigger: Shortcut? = nil, user entries: [String: Entry] = [:], patterns: [Pattern]? = nil) -> EffectiveConfig {
    ConfigStore.effective(from: UserConfig(trigger: trigger, entries: entries, patterns: patterns))
}

func cacheEntry(_ bundleID: String, paths: [[String]], patterns: [Pattern], version: String = "1") -> CacheEntry {
    let t = tree(specs: paths.map { spec($0) })
    return CacheEntry(bundleID: bundleID, version: version, tree: t, itemCount: t.flattened().count,
                      readMilliseconds: 1, lookup: PatternMatcher.best(in: t, patterns: patterns))
}

func down(_ code: UInt16, _ mods: Modifiers, repeat isRepeat: Bool = false, ours: Bool = false) -> KeyEventInfo {
    KeyEventInfo(keyCode: code, modifiers: mods, isKeyDown: true, isRepeat: isRepeat, isOurs: ours)
}
func up(_ code: UInt16, _ mods: Modifiers) -> KeyEventInfo {
    KeyEventInfo(keyCode: code, modifiers: mods, isKeyDown: false, isRepeat: false, isOurs: false)
}
