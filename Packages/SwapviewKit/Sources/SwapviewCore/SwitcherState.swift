import Foundation

/// How the panel was opened and whether letting go of the modifiers switches.
public enum SwitcherMode: Sendable, Equatable {
    /// The shortcut's modifiers are held: releasing them switches to the selection.
    case held
    /// The panel stays open until Return, a click or Escape: after typing a filter, or when opened from the
    /// menu bar.
    case latched
}

/// Things you can do to the selected window from the panel.
public enum WindowAction: String, Sendable, CaseIterable {
    case close
    case minimize
    case hide
    case quit

    /// The key that does it: W, M, H, Q.
    public var key: String {
        switch self {
        case .close: "W"
        case .minimize: "M"
        case .hide: "H"
        case .quit: "Q"
        }
    }

    public var title: String {
        switch self {
        case .close: "Close"
        case .minimize: "Minimize"
        case .hide: "Hide"
        case .quit: "Quit"
        }
    }

    init?(key: String) {
        guard let action = Self.allCases.first(where: { $0.key.lowercased() == key.lowercased() }) else { return nil }
        self = action
    }
}

public enum MoveDirection: Sendable, Equatable {
    case left, right, up, down
}

/// What a key press means inside the panel.
public enum SwitcherCommand: Sendable, Equatable {
    case next
    case previous
    case move(MoveDirection)
    case first
    case last
    case commit
    /// Escape: clears the filter if there is one, otherwise closes the panel without switching.
    case escape
    case type(String)
    case deleteBackward
    /// Space while holding: start a filter without a first letter (to type Q, W, M or H).
    case startFilter
    case perform(WindowAction)
    case ignore
}

/// Turns key presses into switcher commands. Pure, so every rule is unit tested.
///
/// While the modifiers are held, Q, W, M and H act on the selected window and any other letter starts a
/// filter (the panel then stays open). In a filter, letters type and ⌘Q, ⌘W, ⌘M and ⌘H act.
public enum SwitcherKeys {
    public static func command(
        keyCode: UInt16, characters: String?, modifiers: KeyShortcut.Modifiers, mode: SwitcherMode
    ) -> SwitcherCommand {
        switch keyCode {
        case KeyCode.tab: return modifiers.contains(.shift) ? .previous : .next
        case KeyCode.leftArrow: return .move(.left)
        case KeyCode.rightArrow: return .move(.right)
        case KeyCode.upArrow: return .move(.up)
        case KeyCode.downArrow: return .move(.down)
        case KeyCode.home, KeyCode.pageUp: return .first
        case KeyCode.end, KeyCode.pageDown: return .last
        case KeyCode.returnKey, KeyCode.keypadEnter: return .commit
        case KeyCode.escape: return .escape
        case KeyCode.delete, KeyCode.forwardDelete: return .deleteBackward
        default: break
        }
        guard let characters, let character = characters.first, characters.count == 1 else { return .ignore }
        let text = String(character)
        switch mode {
        case .held:
            if keyCode == KeyCode.space { return .startFilter }
            if let action = WindowAction(key: text) { return .perform(action) }
            return isTypeable(character) ? .type(text.lowercased()) : .ignore
        case .latched:
            if modifiers.contains(.command) {
                return WindowAction(key: text).map(SwitcherCommand.perform) ?? .ignore
            }
            if keyCode == KeyCode.space { return .type(" ") }
            return isTypeable(character) ? .type(text.lowercased()) : .ignore
        }
    }

    static func isTypeable(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character.isPunctuation || character.isSymbol
    }
}

/// The panel's contents and selection.
public struct SwitcherState: Sendable, Equatable {
    /// Every window the panel can show, most recent first (filters from Settings already applied).
    public private(set) var entries: [WindowEntry]
    /// The windows shown now (after the typed filter).
    public private(set) var visible: [WindowEntry]
    public private(set) var query: String = ""
    public var mode: SwitcherMode
    public private(set) var selectedID: WindowNumber?

    /// - Parameter backwards: opened with Shift (selects the last window instead of the second).
    public init(entries: [WindowEntry], mode: SwitcherMode, backwards: Bool = false) {
        self.entries = entries
        visible = entries
        self.mode = mode
        if backwards {
            selectedID = entries.last?.id
        } else {
            // The first window is the one you're in; the switcher starts on the one before it.
            selectedID = entries.count > 1 ? entries[1].id : entries.first?.id
        }
    }

    public var selectedIndex: Int? {
        guard let selectedID else { return nil }
        return visible.firstIndex { $0.id == selectedID }
    }

    public var selected: WindowEntry? {
        selectedIndex.map { visible[$0] }
    }

    public mutating func select(_ id: WindowNumber) {
        guard visible.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }

    public mutating func selectNext() { step(1) }
    public mutating func selectPrevious() { step(-1) }

    public mutating func selectFirst() { selectedID = visible.first?.id }
    public mutating func selectLast() { selectedID = visible.last?.id }

    private mutating func step(_ delta: Int) {
        guard !visible.isEmpty else { selectedID = nil; return }
        let current = selectedIndex ?? (delta > 0 ? -1 : 0)
        let next = ((current + delta) % visible.count + visible.count) % visible.count
        selectedID = visible[next].id
    }

    /// Arrow keys in a grid of `columns`. Left and right wrap through the whole sheet; up and down stay in the
    /// column, and down from a row with nothing below goes to the last frame.
    public mutating func move(_ direction: MoveDirection, columns: Int) {
        guard !visible.isEmpty else { return }
        guard let index = selectedIndex else { selectFirst(); return }
        let columns = max(1, columns)
        switch direction {
        case .left: step(-1)
        case .right: step(1)
        case .up:
            if index - columns >= 0 { selectedID = visible[index - columns].id }
        case .down:
            if index + columns < visible.count {
                selectedID = visible[index + columns].id
            } else if index / columns < (visible.count - 1) / columns {
                selectedID = visible[visible.count - 1].id
            }
        }
    }

    // MARK: Filter

    public mutating func type(_ text: String) {
        mode = .latched
        setQuery(query + text)
    }

    public mutating func deleteBackward() {
        guard !query.isEmpty else { return }
        setQuery(String(query.dropLast()))
    }

    public mutating func clearQuery() {
        setQuery("")
    }

    public mutating func setQuery(_ text: String) {
        query = text
        let previous = selectedID
        visible = SearchMatcher.filter(entries, query: query)
        if query.isEmpty, let previous, visible.contains(where: { $0.id == previous }) {
            selectedID = previous
        } else {
            // The best match.
            selectedID = visible.first?.id
        }
    }

    // MARK: Changes while open

    /// Replaces the windows (after closing or quitting something), keeping the selection when it still exists,
    /// otherwise moving to the window that took its place.
    public mutating func replaceEntries(_ newEntries: [WindowEntry]) {
        let oldIndex = selectedIndex
        let previous = selectedID
        entries = newEntries
        visible = SearchMatcher.filter(entries, query: query)
        if let previous, visible.contains(where: { $0.id == previous }) {
            selectedID = previous
        } else if visible.isEmpty {
            selectedID = nil
        } else {
            selectedID = visible[min(oldIndex ?? 0, visible.count - 1)].id
        }
    }

    public mutating func remove(_ ids: Set<WindowNumber>) {
        replaceEntries(entries.filter { !ids.contains($0.id) })
    }

    /// Updates one window (minimized, hidden) without moving the selection.
    public mutating func update(_ entry: WindowEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) { entries[index] = entry }
        if let index = visible.firstIndex(where: { $0.id == entry.id }) { visible[index] = entry }
    }

    /// "3 of 14", for VoiceOver.
    public var positionDescription: String? {
        selectedIndex.map { "\($0 + 1) of \(visible.count)" }
    }
}
