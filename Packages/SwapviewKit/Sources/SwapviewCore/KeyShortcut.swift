import Foundation

/// A global shortcut: a key (virtual key code) plus modifiers. Swapview's shortcuts are held: the panel stays
/// open while the modifiers are down.
public struct KeyShortcut: Sendable, Codable, Hashable, CustomStringConvertible {
    public struct Modifiers: OptionSet, Sendable, Codable, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)

        /// The modifiers that can be held to keep the panel open (Shift alone can't: it moves backwards).
        public static let holdable: Modifiers = [.control, .option, .command]

        /// In the order macOS menus show them: ⌃⌥⇧⌘.
        public var symbols: String {
            var text = ""
            if contains(.control) { text += "⌃" }
            if contains(.option) { text += "⌥" }
            if contains(.shift) { text += "⇧" }
            if contains(.command) { text += "⌘" }
            return text
        }

        /// Names for VoiceOver and sentences: "Option", "Control-Option".
        public var names: [String] {
            var names: [String] = []
            if contains(.control) { names.append("Control") }
            if contains(.option) { names.append("Option") }
            if contains(.shift) { names.append("Shift") }
            if contains(.command) { names.append("Command") }
            return names
        }
    }

    public var keyCode: UInt16
    public var modifiers: Modifiers

    public init(keyCode: UInt16, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// ⌥Tab.
    public static let defaultSwitch = KeyShortcut(keyCode: KeyCode.tab, modifiers: .option)
    /// ⌥` (the key above Tab on most layouts).
    public static let defaultAppWindows = KeyShortcut(keyCode: KeyCode.grave, modifiers: .option)
    /// ⌘Tab, when Swapview takes over the system switcher.
    public static let commandTab = KeyShortcut(keyCode: KeyCode.tab, modifiers: .command)

    /// The modifiers held to keep the panel open.
    public var holdModifiers: Modifiers { modifiers.intersection(.holdable) }

    /// "⌥⇥", as menus show shortcuts.
    public var description: String { modifiers.symbols + KeyCode.symbol(for: keyCode) }

    /// Each key cap on its own, for key-cap views: ["⌥", "Tab"].
    public var keyCaps: [String] {
        var caps: [String] = []
        if modifiers.contains(.control) { caps.append("⌃") }
        if modifiers.contains(.option) { caps.append("⌥") }
        if modifiers.contains(.shift) { caps.append("⇧") }
        if modifiers.contains(.command) { caps.append("⌘") }
        caps.append(KeyCode.capLabel(for: keyCode))
        return caps
    }

    /// "Option-Tab", for sentences and VoiceOver.
    public var spokenName: String {
        (modifiers.names + [KeyCode.name(for: keyCode)]).joined(separator: "-")
    }

    public enum Problem: Equatable, Sendable {
        /// The shortcut must be held, so it needs Control, Option or Command.
        case needsHoldModifier
        /// Escape, Return and the arrows are used inside the panel.
        case reservedKey
        /// Both shortcuts would be the same.
        case sameAsOther

        public var message: String {
            switch self {
            case .needsHoldModifier: "Use Control, Option or Command, so the shortcut can be held."
            case .reservedKey: "That key is used inside the switcher. Choose another."
            case .sameAsOther: "The other shortcut already uses this. Choose another."
            }
        }
    }

    /// Checks a shortcut before it's saved. `other` is the app's other switcher shortcut.
    public func validate(against other: KeyShortcut?) -> Problem? {
        if holdModifiers.isEmpty { return .needsHoldModifier }
        if KeyCode.reservedInPanel.contains(keyCode) { return .reservedKey }
        if let other, other.keyCode == keyCode, other.modifiers == modifiers { return .sameAsOther }
        return nil
    }
}

/// Virtual key codes (`kVK_…` in Carbon's Events.h) and how to show them.
public enum KeyCode {
    public static let tab: UInt16 = 48
    public static let grave: UInt16 = 50
    public static let space: UInt16 = 49
    public static let returnKey: UInt16 = 36
    public static let keypadEnter: UInt16 = 76
    public static let escape: UInt16 = 53
    public static let delete: UInt16 = 51
    public static let forwardDelete: UInt16 = 117
    public static let leftArrow: UInt16 = 123
    public static let rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125
    public static let upArrow: UInt16 = 126
    public static let home: UInt16 = 115
    public static let end: UInt16 = 119
    public static let pageUp: UInt16 = 116
    public static let pageDown: UInt16 = 121

    static let reservedInPanel: Set<UInt16> = [escape, returnKey, keypadEnter, leftArrow, rightArrow, upArrow, downArrow, delete]

    /// US-layout characters for the letter and number keys, used when the live keyboard layout can't be read.
    static let usCharacters: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q",
        13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5",
        24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I",
        35: "P", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M",
        47: ".", 50: "`",
    ]

    static let functionKeys: [UInt16: Int] = [
        122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10, 103: 11, 111: 12,
    ]

    /// The keyboard layout's character for a key, when the app has looked it up (set by the app at launch).
    nonisolated(unsafe) public static var layoutCharacter: (UInt16) -> String? = { _ in nil }

    public static func symbol(for keyCode: UInt16) -> String {
        switch keyCode {
        case tab: "⇥"
        case space: "Space"
        case returnKey, keypadEnter: "↩"
        case escape: "⎋"
        case delete: "⌫"
        case forwardDelete: "⌦"
        case leftArrow: "←"
        case rightArrow: "→"
        case upArrow: "↑"
        case downArrow: "↓"
        default: character(for: keyCode)
        }
    }

    public static func capLabel(for keyCode: UInt16) -> String {
        switch keyCode {
        case tab: "Tab"
        case space: "Space"
        case returnKey, keypadEnter: "Return"
        case escape: "Esc"
        default: symbol(for: keyCode)
        }
    }

    public static func name(for keyCode: UInt16) -> String {
        switch keyCode {
        case tab: "Tab"
        case space: "Space"
        case grave: "Grave Accent"
        case returnKey, keypadEnter: "Return"
        case escape: "Escape"
        case delete: "Delete"
        case leftArrow: "Left Arrow"
        case rightArrow: "Right Arrow"
        case upArrow: "Up Arrow"
        case downArrow: "Down Arrow"
        default: character(for: keyCode)
        }
    }

    static func character(for keyCode: UInt16) -> String {
        if let live = layoutCharacter(keyCode), !live.isEmpty { return live.uppercased() }
        if let us = usCharacters[keyCode] { return us }
        if let function = functionKeys[keyCode] { return "F\(function)" }
        return "Key \(keyCode)"
    }
}
