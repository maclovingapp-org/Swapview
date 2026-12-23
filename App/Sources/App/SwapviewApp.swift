import AppKit
import MaclovingKit
import MaclovingOnboarding
import SwapviewCore
import SwapviewUI
import SwiftUI

@main
struct SwapviewApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var controller = AppController.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarMenu(controller: controller)
        } label: {
            Image(nsImage: Glyph.sheet.image(size: 18))
                .accessibilityLabel("Swapview")
        }
        .menuBarExtraStyle(.menu)
        .commands {
            MaclovingCommands(macloving: controller.macloving)
            MaclovingOnboardingCommand(style: Onboarding.style) { Onboarding.pages() }
            SwapviewCommands(controller: controller)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppController.shared.start()
            if !DebugSupport.suppressOnboarding {
                Onboarding.showIfNeeded()
            }
            DebugSupport.start()
        }
    }

    /// Opening Swapview again (from Finder or Spotlight) shows Settings: it has no Dock icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MainActor.assumeIsolated { AppController.shared.showSettings() }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

/// The menu bar icon's menu.
struct MenuBarMenu: View {
    @ObservedObject var controller: AppController

    var body: some View {
        let settings = controller.settings
        Button("Show All Windows") { controller.showSwitcherFromMenu(.allWindows) }
            .keyboardShortcut(settings.switchShortcut.menuShortcut)
        Button("Show This App’s Windows") { controller.showSwitcherFromMenu(.currentApp) }
            .keyboardShortcut(settings.appWindowsShortcut.menuShortcut)
        Divider()
        if !controller.accessibilityAllowed {
            Button("Allow Accessibility…") { Permissions.openAccessibilitySettings() }
        }
        Toggle("Use Command-Tab", isOn: Binding(get: { settings.takeOverCommandTab }, set: { on in controller.update { $0.takeOverCommandTab = on } }))
        Toggle("Pause Swapview", isOn: Binding(get: { settings.isPaused }, set: { on in controller.update { $0.isPaused = on } }))
        Divider()
        Button("Settings…") { controller.showSettings() }
            .keyboardShortcut(",")
        Button(MaclovingOnboarding.welcomeTitle) { Onboarding.show() }
        Button("About Swapview") {
            NSApp.activate()
            MaclovingAbout.show()
        }
        Button("Check for Updates…") { controller.macloving.updates.checkForUpdates() }
        Divider()
        Button("Quit Swapview") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

/// The main menu's commands (shown while Settings is open).
struct SwapviewCommands: Commands {
    @ObservedObject var controller: AppController

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { controller.showSettings() }
                .keyboardShortcut(",")
        }
        CommandGroup(replacing: .newItem) {}
        CommandMenu("Switcher") {
            Button("Show All Windows") { controller.showSwitcherFromMenu(.allWindows) }
                .keyboardShortcut("1", modifiers: [.command, .option])
            Button("Show This App’s Windows") { controller.showSwitcherFromMenu(.currentApp) }
                .keyboardShortcut("2", modifiers: [.command, .option])
            Divider()
            Toggle("Use Command-Tab", isOn: Binding(
                get: { controller.settings.takeOverCommandTab }, set: { on in controller.update { $0.takeOverCommandTab = on } }
            ))
            Toggle("Pause Swapview", isOn: Binding(
                get: { controller.settings.isPaused }, set: { on in controller.update { $0.isPaused = on } }
            ))
            .keyboardShortcut("p", modifiers: [.command, .option])
            Divider()
            Button("Shortcuts…") { controller.showSettings(section: .general) }
            Button("Windows…") { controller.showSettings(section: .windows) }
            Button("Pictures…") { controller.showSettings(section: .pictures) }
            Button("Excluded Apps…") { controller.showSettings(section: .excluded) }
            Divider()
            Button("Open Accessibility Settings") { Permissions.openAccessibilitySettings() }
            Button("Open Screen Recording Settings") { Permissions.openScreenRecordingSettings() }
        }
    }
}

extension KeyShortcut {
    /// The shortcut as a menu shows it (the global hot key fires first, so the menu item never doubles it).
    var menuShortcut: KeyboardShortcut? {
        let key: KeyEquivalent
        switch keyCode {
        case KeyCode.tab: key = .tab
        case KeyCode.space: key = .space
        default:
            guard let character = KeyCode.capLabel(for: keyCode).lowercased().first, KeyCode.capLabel(for: keyCode).count == 1 else { return nil }
            key = KeyEquivalent(character)
        }
        return KeyboardShortcut(key, modifiers: eventModifiers)
    }

    /// For showing the shortcut next to a menu item.
    var eventModifiers: EventModifiers {
        var result: EventModifiers = []
        if modifiers.contains(.command) { result.insert(.command) }
        if modifiers.contains(.option) { result.insert(.option) }
        if modifiers.contains(.control) { result.insert(.control) }
        if modifiers.contains(.shift) { result.insert(.shift) }
        return result
    }
}
