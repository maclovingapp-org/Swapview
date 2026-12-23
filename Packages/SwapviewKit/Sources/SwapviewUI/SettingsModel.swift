import AppKit
import Observation
import SwapviewCore
import SwiftUI

public enum SettingsSection: String, CaseIterable, Identifiable, Sendable {
    case general
    case windows
    case pictures
    case excluded

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .general: "General"
        case .windows: "Windows"
        case .pictures: "Pictures"
        case .excluded: "Excluded Apps"
        }
    }

    public var glyph: Glyph {
        switch self {
        case .general: .sliders
        case .windows: .spaces
        case .pictures: .picture
        case .excluded: .ban
        }
    }
}

/// A macOS privacy permission as Settings shows it.
public enum PermissionState: Equatable, Sendable {
    case allowed
    case notAllowed
    /// Allowed in System Settings, but macOS only applies it after Swapview restarts.
    case needsRestart
}

/// Whether the Command-Tab takeover is working.
public enum CommandTabState: Equatable, Sendable {
    case off
    case active
    /// Turned on, but the keyboard hook couldn't be made. Option-Tab still works.
    case unavailable(reason: String)
}

/// Which shortcut a recorder edits.
public enum ShortcutField: Hashable, Sendable {
    case switchWindows
    case appWindows
}

/// An app as the exclusion list shows it.
public struct AppSummary: Identifiable, Hashable, Sendable {
    public var bundleID: String
    public var name: String
    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// What Settings needs from the app: state to show and actions to run. The app fills it in; views read it.
@MainActor
@Observable
public final class SettingsModel {
    public var settings: SwapviewSettings {
        didSet { if settings != oldValue { onChange(settings) } }
    }
    public var section: SettingsSection = .general
    public var accessibility: PermissionState = .notAllowed
    public var screenRecording: PermissionState = .notAllowed
    public var commandTab: CommandTabState = .off
    public var openAtLogin = false
    /// Why open at login couldn't change, when it couldn't.
    public var openAtLoginProblem: String?
    /// A shortcut that couldn't be registered (another app has it).
    public var shortcutProblems: [ShortcutField: String] = [:]
    /// The settings file was damaged or newer (from `SettingsStore`).
    public var storageIssue: String?
    /// The recorder that's listening, so the app can pause its global shortcuts meanwhile.
    public var recording: ShortcutField?
    /// Apps that are running now, for "Add App".
    public var runningApps: [AppSummary] = []

    @ObservationIgnored public var onChange: (SwapviewSettings) -> Void = { _ in }
    @ObservationIgnored public var openAccessibilitySettings: () -> Void = {}
    @ObservationIgnored public var openScreenRecordingSettings: () -> Void = {}
    /// Asks macOS for Screen Recording (adds Swapview to the list) and opens the pane.
    @ObservationIgnored public var requestScreenRecording: () -> Void = {}
    @ObservationIgnored public var restart: () -> Void = {}
    @ObservationIgnored public var setOpenAtLogin: (Bool) -> Void = { _ in }
    /// Shows an Open panel for an app and returns it.
    @ObservationIgnored public var chooseApp: () -> AppSummary? = { nil }
    @ObservationIgnored public var refreshRunningApps: () -> Void = {}
    @ObservationIgnored public var showWelcome: () -> Void = {}
    /// The app's icon for a bundle ID.
    @ObservationIgnored public var icon: (String) -> NSImage? = { _ in nil }
    /// App names for excluded bundle IDs.
    @ObservationIgnored public var appName: (String) -> String = { $0 }

    public init(settings: SwapviewSettings) {
        self.settings = settings
    }

    /// Updates a shortcut after validation. Returns the problem when it's refused.
    @discardableResult
    public func setShortcut(_ shortcut: KeyShortcut, for field: ShortcutField) -> KeyShortcut.Problem? {
        let other = field == .switchWindows ? settings.appWindowsShortcut : settings.switchShortcut
        if let problem = shortcut.validate(against: other) { return problem }
        switch field {
        case .switchWindows: settings.switchShortcut = shortcut
        case .appWindows: settings.appWindowsShortcut = shortcut
        }
        return nil
    }

    public func shortcut(for field: ShortcutField) -> KeyShortcut {
        field == .switchWindows ? settings.switchShortcut : settings.appWindowsShortcut
    }

    public var excludedApps: [AppSummary] {
        settings.excludedBundleIDs.map { AppSummary(bundleID: $0, name: appName($0)) }
    }
}
