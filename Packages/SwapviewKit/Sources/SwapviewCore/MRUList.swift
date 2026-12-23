import Foundation

/// Most-recently-used order of windows across all apps. The app touches a window when it gets focus (app
/// activation, focused-window changes); the switcher lists windows in this order.
public struct MRUList: Sendable, Equatable {
    public private(set) var order: [WindowNumber] = []
    public let capacity: Int

    public init(capacity: Int = 400) {
        self.capacity = capacity
    }

    /// Moves a window to the front.
    public mutating func touch(_ window: WindowNumber) {
        order.removeAll { $0 == window }
        order.insert(window, at: 0)
        if order.count > capacity { order.removeLast(order.count - capacity) }
    }

    public mutating func remove(_ window: WindowNumber) {
        order.removeAll { $0 == window }
    }

    /// Forgets windows that no longer exist.
    public mutating func prune(keeping existing: Set<WindowNumber>) {
        order.removeAll { !existing.contains($0) }
    }

    /// Adds windows Swapview hasn't seen focused yet behind the known ones, keeping the order given (the
    /// window server's front-to-back order is the best guess for them).
    public mutating func seed(_ windows: [WindowNumber]) {
        let known = Set(order)
        for window in windows where !known.contains(window) {
            order.append(window)
        }
        if order.count > capacity { order.removeLast(order.count - capacity) }
    }

    /// Sorts entries most recent first. Entries the list doesn't know keep their relative order, after the
    /// known ones.
    public func sorted(_ entries: [WindowEntry]) -> [WindowEntry] {
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return entries.enumerated().sorted { lhs, rhs in
            switch (rank[lhs.element.id], rank[rhs.element.id]) {
            case let (l?, r?): l < r
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): lhs.offset < rhs.offset
            }
        }.map(\.element)
    }
}
