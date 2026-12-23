import AppKit
import ApplicationServices
import MaclovingKit
import OSLog
import SwapviewCore
import SwapviewUI
import SwiftUI

/// Owns everything: settings, permissions, shortcuts, the ⌘Tab takeover, the switcher and the windows.
@MainActor
final class AppController: ObservableObject {
    static let shared = AppController()

    /// Swapview's Macloving object (updates, Report a Problem). Created here and nowhere else.
    let macloving = Macloving(appSlug: "swapview")

    let store: SettingsStore
    let settingsModel: SettingsModel
    let tracker = ActivityTracker()
    let switcher: SwitcherController
    private let hotKeys = HotKeys()
    private let commandTab = CommandTabTap()
    private var settingsWindow: SettingsWindowController?
    private var accessibilityObserver: NSObjectProtocol?
    private var screenRecordingRequested = false
    private let log = Logger(subsystem: "com.macloving.swapview", category: "app")
    let fixtures: Bool

    @Published private(set) var settings: SwapviewSettings
    @Published private(set) var accessibilityAllowed = false

    private init() {
        fixtures = DebugSupport.fixtureCount != nil
        let directory = DebugSupport.settingsDirectory ?? SettingsStore.defaultDirectory()
        store = SettingsStore(directory: directory)
        let loaded = store.load()
        settings = loaded
        settingsModel = SettingsModel(settings: loaded)
        let source: WindowSource = DebugSupport.fixtureCount.map { FixtureWindowSource(count: $0) } ?? LiveWindowSource()
        switcher = SwitcherController(tracker: tracker, source: source, fixtures: fixtures)
    }

    // MARK: - Launch

    func start() {
        Typeface.register()
        KeyCode.layoutCharacter = KeyboardLayout.character(for:)
        settingsModel.storageIssue = store.issue?.message
        wireSettingsModel()
        wireSwitcher()
        accessibilityAllowed = Permissions.accessibilityAllowed
        refreshPermissionStates()
        tracker.start()
        applyShortcuts()
        applyCommandTab()
        observeAccessibilityChanges()
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPermissionStates() }
        }
        log.info("Swapview started")
    }

    // MARK: - Settings

    private func wireSettingsModel() {
        let model = settingsModel
        model.onChange = { [weak self] settings in self?.settingsChanged(settings) }
        model.openAccessibilitySettings = { Permissions.openAccessibilitySettings() }
        model.openScreenRecordingSettings = { Permissions.openScreenRecordingSettings() }
        model.requestScreenRecording = { [weak self] in
            self?.screenRecordingRequested = true
            Permissions.requestScreenRecording()
            self?.refreshPermissionStates()
        }
        model.restart = { Permissions.restart() }
        model.setOpenAtLogin = { [weak self] enabled in
            guard let self else { return }
            settingsModel.openAtLoginProblem = LoginItem.set(enabled)
            settingsModel.openAtLogin = LoginItem.isEnabled
        }
        model.openAtLogin = LoginItem.isEnabled
        model.chooseApp = { AppChooser.choose() }
        model.refreshRunningApps = { [weak model] in
            model?.runningApps = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
                .compactMap { app in app.bundleIdentifier.map { AppSummary(bundleID: $0, name: app.localizedName ?? $0) } }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
        model.icon = { AppChooser.icon(for: $0) }
        model.appName = { AppChooser.name(for: $0) }
        model.showWelcome = { Onboarding.show() }

        // Pause shortcuts while a recorder listens, so ⌥Tab can be typed into it.
        withObservationTracking { _ = model.recording } onChange: { [weak self] in
            Task { @MainActor in self?.recordingChanged() }
        }
    }

    private func recordingChanged() {
        applyShortcuts()
        withObservationTracking { _ = settingsModel.recording } onChange: { [weak self] in
            Task { @MainActor in self?.recordingChanged() }
        }
    }

    private func settingsChanged(_ new: SwapviewSettings) {
        let old = settings
        settings = new
        do {
            try store.save(new)
        } catch {
            settingsModel.storageIssue = "Swapview couldn’t save its settings: \(error.localizedDescription)"
        }
        if old.switchShortcut != new.switchShortcut || old.appWindowsShortcut != new.appWindowsShortcut || old.isPaused != new.isPaused {
            applyShortcuts()
        }
        if old.takeOverCommandTab != new.takeOverCommandTab || old.isPaused != new.isPaused { applyCommandTab() }
    }

    /// Changes a setting from a menu command.
    func update(_ change: (inout SwapviewSettings) -> Void) {
        var copy = settingsModel.settings
        change(&copy)
        settingsModel.settings = copy
    }

    // MARK: - Shortcuts

    private func applyShortcuts() {
        hotKeys.unregister()
        settingsModel.shortcutProblems = [:]
        guard !settings.isPaused, settingsModel.recording == nil else { return }
        let failures = hotKeys.register(switchShortcut: settings.switchShortcut, appShortcut: settings.appWindowsShortcut)
        for failure in failures {
            switch failure {
            case .switchWindows:
                settingsModel.shortcutProblems[.switchWindows] = "macOS refused \(settings.switchShortcut.description): another app already uses it. Choose another."
            case .appWindows:
                settingsModel.shortcutProblems[.appWindows] = "macOS refused \(settings.appWindowsShortcut.description): another app already uses it. Choose another."
            }
        }
    }

    private func applyCommandTab() {
        commandTab.stop()
        guard settings.takeOverCommandTab, !settings.isPaused else {
            settingsModel.commandTab = .off
            return
        }
        if let problem = commandTab.start() {
            settingsModel.commandTab = .unavailable(reason: problem)
            log.notice("Command-Tab takeover unavailable")
        } else {
            settingsModel.commandTab = .active
        }
    }

    private func wireSwitcher() {
        switcher.settings = { [weak self] in self?.settings ?? SwapviewSettings() }
        switcher.picturesAllowed = { [weak self] in
            guard let self else { return false }
            return fixtures || Permissions.screenRecordingAllowed
        }
        hotKeys.onPress = { [weak self] action in
            guard let self else { return }
            switch action {
            case .allForward: switcher.trigger(.allWindows, backwards: false, hold: settings.switchShortcut.holdModifiers)
            case .allBackward: switcher.trigger(.allWindows, backwards: true, hold: settings.switchShortcut.holdModifiers)
            case .appForward: switcher.trigger(.currentApp, backwards: false, hold: settings.appWindowsShortcut.holdModifiers)
            case .appBackward: switcher.trigger(.currentApp, backwards: true, hold: settings.appWindowsShortcut.holdModifiers)
            }
        }
        commandTab.onCommandTab = { [weak self] backwards in
            self?.switcher.trigger(.allWindows, backwards: backwards, hold: .command)
        }
    }

    /// From the menu bar: a panel that stays open until you pick (keyboard or pointer) or press Escape.
    func showSwitcherFromMenu(_ kind: SwitcherController.Kind) {
        // Let the menu close first so the panel can take keyboard focus.
        DispatchQueue.main.async { [weak self] in
            self?.switcher.trigger(kind, backwards: false, hold: [], latched: true)
        }
    }

    // MARK: - Permissions

    private func observeAccessibilityChanges() {
        // Posted when the Accessibility list changes; the new state takes a moment to apply.
        accessibilityObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                MainActor.assumeIsolated { self?.accessibilityMayHaveChanged() }
            }
        }
    }

    private func accessibilityMayHaveChanged() {
        let allowed = Permissions.accessibilityAllowed
        guard allowed != accessibilityAllowed else { return }
        accessibilityAllowed = allowed
        refreshPermissionStates()
        if allowed {
            tracker.observeRunningApps()
            applyCommandTab()
        }
    }

    func refreshPermissionStates() {
        let ax = Permissions.accessibilityAllowed
        if ax != accessibilityAllowed {
            accessibilityAllowed = ax
            if ax { tracker.observeRunningApps(); applyCommandTab() }
        }
        settingsModel.accessibility = fixtures || ax ? .allowed : .notAllowed
        if fixtures || Permissions.screenRecordingAllowed {
            settingsModel.screenRecording = .allowed
        } else {
            settingsModel.screenRecording = screenRecordingRequested ? .needsRestart : .notAllowed
        }
    }

    // MARK: - Windows

    func showSettings(section: SettingsSection? = nil) {
        if let section { settingsModel.section = section }
        refreshPermissionStates()
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(model: settingsModel)
        }
        settingsWindow?.show()
    }

    var settingsWindowNumber: Int? { settingsWindow?.window?.windowNumber }
}
