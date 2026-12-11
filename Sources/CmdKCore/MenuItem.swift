import Foundation

/// One item in an app's menu bar. Items with children are submenus.
public struct MenuItem: Codable, Hashable, Sendable {
    public var title: String
    public var path: [String]
    public var shortcut: Shortcut?
    public var enabled: Bool
    public var children: [MenuItem]

    public init(title: String, path: [String], shortcut: Shortcut?, enabled: Bool, children: [MenuItem]) {
        self.title = title
        self.path = path
        self.shortcut = shortcut
        self.enabled = enabled
        self.children = children
    }
}

extension Array where Element == MenuItem {
    /// Every item, parents included, depth-first in menu order.
    public func flattened() -> [MenuItem] {
        var out: [MenuItem] = []
        func visit(_ items: [MenuItem]) {
            for item in items {
                out.append(item)
                visit(item.children)
            }
        }
        visit(self)
        return out
    }

    /// The item at exactly this path of titles, if any.
    public func item(at path: [String]) -> MenuItem? {
        var level = self
        var found: MenuItem?
        for title in path {
            guard let next = MenuTitle.pick(level, matching: title, title: \.title) else { return nil }
            found = next
            level = next.children
        }
        return found
    }
}

/// How a saved title finds a live menu item: exactly if possible, else ignoring a trailing "…"/"..."
/// and case, so an app adding or dropping an ellipsis doesn't break a saved path.
public enum MenuTitle {
    public static func pick<T>(_ candidates: [T], matching wanted: String, title: (T) -> String?) -> T? {
        if let exact = candidates.first(where: { title($0) == wanted }) { return exact }
        let key = PatternMatcher.normalize(wanted).lowercased()
        return candidates.first { title($0).map { PatternMatcher.normalize($0).lowercased() } == key }
    }
}

public struct MenuTreeError: Error, CustomStringConvertible {
    public let description: String
}

public enum MenuTreeCheck {
    /// A read that returned no menus beyond the app menu is untrustworthy (app still starting, or quitting).
    public static func validate(_ tree: [MenuItem]) throws {
        guard tree.count >= 2 else {
            throw MenuTreeError(description: tree.isEmpty ? "no menus were readable" : "only the app menu was readable")
        }
    }
}
