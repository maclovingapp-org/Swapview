import AppKit
import ApplicationServices
import SwapviewCore

/// Switching to, closing, minimizing, hiding and quitting windows, with public APIs only. Closing presses the
/// window's own close button and quitting asks the app to quit, so each app's unsaved-changes prompts still
/// appear exactly as they would if you did it yourself.
enum WindowActions {
    /// Brings a window to the front: unhides or unminimizes it if needed, raises it, and activates its app.
    /// Returns false when the window had no Accessibility element (another Space); the caller then waits for
    /// the Space to change and calls `raiseAfterSpaceChange`.
    @MainActor
    static func focus(_ entry: WindowEntry, window: AXRef?) async -> Bool {
        guard let app = NSRunningApplication(processIdentifier: entry.pid) else { return false }
        if app.isHidden { app.unhide() }
        let appRef = AXRef.application(entry.pid)
        guard let window else {
            // On another Space: activating the app makes macOS switch to a Space where it has windows.
            app.activate(options: [])
            await Task.detached { _ = appRef.set(kAXFrontmostAttribute, kCFBooleanTrue) }.value
            return false
        }
        await Task.detached {
            if entry.placement == .minimized || window.bool(kAXMinimizedAttribute) == true {
                window.set(kAXMinimizedAttribute, kCFBooleanFalse)
            }
            window.set(kAXMainAttribute, kCFBooleanTrue)
            window.perform(kAXRaiseAction)
            appRef.set(kAXFrontmostAttribute, kCFBooleanTrue)
        }.value
        app.activate(options: [])
        // Some apps bring their own front window forward on activation; raise ours once more after it.
        _ = await Task.detached { window.perform(kAXRaiseAction) }.value
        return true
    }

    /// After a Space change, finds the window among the app's (now visible) windows and raises it.
    static func raiseAfterSpaceChange(_ entry: WindowEntry) -> Bool {
        guard let windows = LiveWindowSource.axWindows(pid: entry.pid) else { return false }
        let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let records = list.compactMap(CGWindowRecord.init(dictionary:)).filter { $0.pid == entry.pid }
        let pairs = WindowInventory.match(ax: windows.map(\.0), cg: records)
        guard let index = pairs.first(where: { $0.value == entry.id })?.key,
              let ref = windows.first(where: { $0.0.index == index })?.1 else { return false }
        ref.set(kAXMainAttribute, kCFBooleanTrue)
        ref.perform(kAXRaiseAction)
        AXRef.application(entry.pid).set(kAXFrontmostAttribute, kCFBooleanTrue)
        return true
    }

    enum Outcome: Equatable {
        case done
        /// Couldn't, with a short reason for the panel.
        case failed(String)
    }

    @MainActor
    static func perform(_ action: WindowAction, on entry: WindowEntry, window: AXRef?) async -> Outcome {
        guard let app = NSRunningApplication(processIdentifier: entry.pid) else { return .failed("\(entry.appName) isn’t running.") }
        switch action {
        case .quit:
            return app.terminate() ? .done : .failed("\(entry.appName) didn’t quit.")
        case .hide:
            return app.hide() || app.isHidden ? .done : .failed("\(entry.appName) can’t be hidden.")
        case .close:
            guard let window else { return .failed("Windows on another Space can’t be closed from here.") }
            let pressed = await Task.detached { () -> Bool in
                guard let button = window.element(kAXCloseButtonAttribute) else { return false }
                return button.perform(kAXPressAction)
            }.value
            return pressed ? .done : .failed("This window has no close button.")
        case .minimize:
            guard let window else { return .failed("Windows on another Space can’t be minimized from here.") }
            if entry.placement == .minimized { return .done }
            let ok = await Task.detached { window.set(kAXMinimizedAttribute, kCFBooleanTrue) }.value
            return ok ? .done : .failed("This window can’t be minimized.")
        }
    }
}
