import Foundation

/// The menu tree as the Settings window shows it: one collapsible group per top-level menu,
/// each a flat list of the items you can run, shown by full path.
public enum MenuOutline {
    public struct Group: Equatable {
        public var title: String
        public var items: [MenuItem]
    }

    /// With a query, only matching items: by their own title, or by a submenu's title (all its items).
    public static func groups(_ tree: [MenuItem], query: String) -> [Group] {
        let q = query.trimmingCharacters(in: .whitespaces)
        var out: [Group] = []
        for top in tree {
            var items: [MenuItem] = []
            func visit(_ list: [MenuItem], parentMatched: Bool) {
                for item in list {
                    let matched = q.isEmpty || parentMatched || item.title.localizedCaseInsensitiveContains(q)
                    if item.children.isEmpty {
                        if matched { items.append(item) }
                    } else {
                        visit(item.children, parentMatched: matched)
                    }
                }
            }
            visit(top.children, parentMatched: q.isEmpty || top.title.localizedCaseInsensitiveContains(q))
            if !items.isEmpty || (q.isEmpty && !top.children.isEmpty) { out.append(Group(title: top.title, items: items)) }
        }
        return out
    }
}
