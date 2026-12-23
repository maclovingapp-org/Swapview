import Foundation

/// Which Spaces the switcher shows windows from.
public enum SpaceScope: String, Sendable, Codable, CaseIterable {
    case current
    case all
}

/// Which displays the switcher shows windows from.
public enum DisplayScope: String, Sendable, Codable, CaseIterable {
    case current
    case all
}

/// Interface text size (macOS has no system-wide text size for third-party apps).
public enum TextSize: String, Sendable, Codable, CaseIterable {
    case standard
    case large

    public var scale: CGFloat {
        switch self {
        case .standard: 1
        case .large: 1.18
        }
    }
}

/// Everything a person can set. Stored as a versioned JSON file (see `SettingsStore`).
public struct SwapviewSettings: Sendable, Codable, Equatable {
    /// The format this build writes. Files with a higher number are refused, never rewritten.
    public static let currentVersion = 1

    public var version: Int = SwapviewSettings.currentVersion
    /// Shows every window (default ⌥Tab). Hold the modifiers; release to switch.
    public var switchShortcut: KeyShortcut = .defaultSwitch
    /// Shows the frontmost app's windows only (default ⌥`).
    public var appWindowsShortcut: KeyShortcut = .defaultAppWindows
    /// ⌘Tab opens Swapview instead of the system app switcher.
    public var takeOverCommandTab: Bool = false
    public var spaces: SpaceScope = .all
    public var displays: DisplayScope = .all
    public var includeMinimized: Bool = true
    public var includeHidden: Bool = true
    /// Apps whose windows never appear, by bundle identifier.
    public var excludedBundleIDs: [String] = []
    /// Show window pictures when Screen Recording is allowed. Off gives the icon-and-title sheet.
    public var showThumbnails: Bool = true
    public var textSize: TextSize = .standard
    /// Swapview ignores its shortcuts while paused.
    public var isPaused: Bool = false

    public init() {}

    enum CodingKeys: String, CodingKey {
        case version, switchShortcut, appWindowsShortcut, takeOverCommandTab, spaces, displays
        case includeMinimized, includeHidden, excludedBundleIDs, showThumbnails, textSize, isPaused
    }

    /// Missing keys take their defaults, so a file from an older build of the same version still opens.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = SwapviewSettings()
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        switchShortcut = try c.decodeIfPresent(KeyShortcut.self, forKey: .switchShortcut) ?? defaults.switchShortcut
        appWindowsShortcut = try c.decodeIfPresent(KeyShortcut.self, forKey: .appWindowsShortcut) ?? defaults.appWindowsShortcut
        takeOverCommandTab = try c.decodeIfPresent(Bool.self, forKey: .takeOverCommandTab) ?? defaults.takeOverCommandTab
        spaces = try c.decodeIfPresent(SpaceScope.self, forKey: .spaces) ?? defaults.spaces
        displays = try c.decodeIfPresent(DisplayScope.self, forKey: .displays) ?? defaults.displays
        includeMinimized = try c.decodeIfPresent(Bool.self, forKey: .includeMinimized) ?? defaults.includeMinimized
        includeHidden = try c.decodeIfPresent(Bool.self, forKey: .includeHidden) ?? defaults.includeHidden
        excludedBundleIDs = try c.decodeIfPresent([String].self, forKey: .excludedBundleIDs) ?? []
        showThumbnails = try c.decodeIfPresent(Bool.self, forKey: .showThumbnails) ?? defaults.showThumbnails
        textSize = try c.decodeIfPresent(TextSize.self, forKey: .textSize) ?? defaults.textSize
        isPaused = try c.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
    }

    /// Adds an app to the exclusions (once).
    public mutating func exclude(bundleID: String) {
        guard !excludedBundleIDs.contains(bundleID) else { return }
        excludedBundleIDs.append(bundleID)
    }

    public mutating func include(bundleID: String) {
        excludedBundleIDs.removeAll { $0 == bundleID }
    }
}
