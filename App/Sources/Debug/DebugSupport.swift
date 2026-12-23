import AppKit
import MaclovingOnboarding
import OSLog
import SwapviewCore
import SwapviewUI

/// Generated windows instead of the live system (Debug fixture mode, for tests and screenshots).
struct FixtureWindowSource: WindowSource {
    let count: Int
    /// Changed by the `fixtures` automation command (Debug), for screenshots at several sizes.
    nonisolated(unsafe) static var override: Int?

    func snapshot(apps: [AppRecord], knownTitles: [WindowNumber: String], ownPID: Int32) -> InventorySnapshot {
        InventorySnapshot(entries: Fixtures.entries(count: Self.override ?? count), axWindows: [:], titles: [:], duration: .milliseconds(1))
    }
}

/// Debug-only switches and automation. In Release builds every property is off and `start()` does nothing.
///
/// Launch arguments (Debug):
/// - `-SwapviewFixtures 20`: generated windows instead of real ones; never touches real windows.
/// - `-SwapviewSettingsDir /path`: keep settings there instead of Application Support.
/// - `-SwapviewNoOnboarding YES`: don't show onboarding on launch.
///
/// Automation (used by script/build_and_run.sh --verify): a distributed notification
/// `com.macloving.swapview.debug` with `cmd`, optional `arg`, and `reply` (a file path for the JSON answer).
@MainActor
enum DebugSupport {
    static var fixtureCount: Int? {
        #if DEBUG
        let value = UserDefaults.standard.integer(forKey: "SwapviewFixtures")
        return value > 0 ? min(value, 80) : nil
        #else
        return nil
        #endif
    }

    static var settingsDirectory: URL? {
        #if DEBUG
        if let path = UserDefaults.standard.string(forKey: "SwapviewSettingsDir") { return URL(fileURLWithPath: path) }
        if fixtureCount != nil { return FileManager.default.temporaryDirectory.appendingPathComponent("SwapviewFixtureSettings") }
        #endif
        return nil
    }

    static var suppressOnboarding: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "SwapviewNoOnboarding") || fixtureCount != nil
        #else
        return false
        #endif
    }

    private static var observer: NSObjectProtocol?

    static func start() {
        #if DEBUG
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.macloving.swapview.debug"), object: nil, queue: .main
        ) { note in
            let info = note.userInfo as? [String: String] ?? [:]
            MainActor.assumeIsolated { handle(info) }
        }
        #endif
    }

    #if DEBUG
    private static func handle(_ info: [String: String]) {
        let controller = AppController.shared
        let switcher = controller.switcher
        let arg = info["arg"] ?? ""
        let wait = Double(info["wait"] ?? "0") ?? 0
        var reply: [String: Any] = [:]
        switch info["cmd"] ?? "" {
        case "state":
            break
        case "open":
            switcher.trigger(arg == "app" ? .currentApp : .allWindows, backwards: false, hold: [], latched: true)
        case "close":
            switcher.close()
        case "key":
            switcher.apply(command(for: arg))
        case "settings":
            controller.showSettings(section: SettingsSection(rawValue: arg))
        case "closeSettings":
            NSApp.windows.first { $0.title == "Swapview Settings" }?.close()
        case "set":
            let parts = arg.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { apply(setting: parts[0], value: parts[1]) }
        case "onboardingSnapshots":
            do {
                let files = try MaclovingOnboarding.writeSnapshots(style: Onboarding.style, to: URL(fileURLWithPath: arg)) { Onboarding.pages() }
                reply["files"] = files.map(\.path)
            } catch {
                reply["error"] = error.localizedDescription
            }
        case "showOnboarding":
            Onboarding.show()
        case "appearance":
            // Swapview's own appearance only; the Mac's setting is never touched.
            NSApp.appearance = arg == "dark" ? NSAppearance(named: .darkAqua) : arg == "light" ? NSAppearance(named: .aqua) : nil
        case "capture":
            // "panel:/path.png" or "settings:/path.png": the window as it is on screen, drawn by Swapview itself.
            let parts = arg.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                let window = parts[0] == "panel" ? switcher.panelWindow : NSApp.windows.first { $0.title == "Swapview Settings" }
                reply["captured"] = window.map { capture($0, to: parts[1]) } ?? false
            }
        case "fixtures":
            FixtureWindowSource.override = Int(arg)
        case "settingsSize":
            let parts = arg.split(separator: "x").compactMap { Double($0) }
            if parts.count == 2, let window = NSApp.windows.first(where: { $0.title == "Swapview Settings" }) {
                var frame = window.frame
                frame.size = CGSize(width: parts[0], height: parts[1])
                window.setFrame(frame, display: true)
            }
        default:
            reply["error"] = "unknown command"
        }
        let path = info["reply"]
        DispatchQueue.main.asyncAfter(deadline: .now() + wait / 1000) {
            MainActor.assumeIsolated {
                var state = switcher.debugState
                for (key, value) in reply { state[key] = value }
                state["panelWindow"] = switcher.panelWindowNumber
                state["settingsWindow"] = controller.settingsWindowNumber ?? -1
                state["accessibility"] = Permissions.accessibilityAllowed
                state["screenRecording"] = Permissions.screenRecordingAllowed
                state["commandTab"] = "\(controller.settingsModel.commandTab)"
                state["fixtures"] = controller.fixtures
                state["mru"] = controller.tracker.mru.order.prefix(12).map { Int($0) }
                state["visible"] = switcher.model.state.visible.map { "\($0.appName): \($0.displayTitle)" }
                if let path, let data = try? JSONSerialization.data(withJSONObject: state, options: [.prettyPrinted, .sortedKeys]) {
                    try? data.write(to: URL(fileURLWithPath: path))
                }
            }
        }
    }

    private static func capture(_ window: NSWindow, to path: String) -> Bool {
        guard let view = window.contentView?.superview ?? window.contentView else { return false }
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? data.write(to: URL(fileURLWithPath: path))) != nil
    }

    private static func command(for name: String) -> SwitcherCommand {
        if name.hasPrefix("type:") { return .type(String(name.dropFirst(5))) }
        if name.hasPrefix("perform:"), let action = WindowAction(rawValue: String(name.dropFirst(8))) { return .perform(action) }
        switch name {
        case "next": return .next
        case "previous": return .previous
        case "left": return .move(.left)
        case "right": return .move(.right)
        case "up": return .move(.up)
        case "down": return .move(.down)
        case "first": return .first
        case "last": return .last
        case "commit": return .commit
        case "escape": return .escape
        case "delete": return .deleteBackward
        default: return .ignore
        }
    }

    private static func apply(setting: String, value: String) {
        let on = value == "1" || value == "true"
        AppController.shared.update { settings in
            switch setting {
            case "spaces": settings.spaces = value == "current" ? .current : .all
            case "displays": settings.displays = value == "current" ? .current : .all
            case "minimized": settings.includeMinimized = on
            case "hidden": settings.includeHidden = on
            case "pictures": settings.showThumbnails = on
            case "commandTab": settings.takeOverCommandTab = on
            case "paused": settings.isPaused = on
            case "textSize": settings.textSize = value == "large" ? .large : .standard
            case "exclude": settings.exclude(bundleID: value)
            case "include": settings.include(bundleID: value)
            default: break
            }
        }
    }
    #endif
}
