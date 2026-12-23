import AppKit
import CoreGraphics
import SwapviewCore

/// Takes over ⌘Tab: a session event tap that sees ⌘Tab before the Dock does and swallows it. Creating an
/// active (filtering) keyboard tap needs Accessibility; nothing else (no Input Monitoring). When the tap can't
/// be made, `start()` says why and ⌥Tab keeps working.
@MainActor
final class CommandTabTap {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    /// ⌘Tab (forward) and ⌘⇧Tab (backward).
    var onCommandTab: (_ backwards: Bool) -> Void = { _ in }
    /// Called if macOS turns the tap off (it does when a tap is slow); Swapview turns it back on.
    private(set) var isRunning = false

    /// nil when running, or the reason it couldn't start.
    func start() -> String? {
        guard tap == nil else { return nil }
        guard AXIsProcessTrusted() else {
            return "Command-Tab needs Accessibility, which isn’t allowed yet. ⌥Tab works meanwhile."
        }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: commandTabCallback, userInfo: refcon
        ) else {
            return "macOS didn’t allow Swapview’s keyboard hook, so ⌘Tab still opens the macOS switcher. ⌥Tab works meanwhile. Try turning Accessibility for Swapview off and on again."
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        isRunning = true
        return nil
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        source = nil
        isRunning = false
    }

    fileprivate func reenable() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    /// Whether an event is ⌘Tab or ⌘⇧Tab (Control and Option not held).
    nonisolated static func isCommandTab(keyCode: Int64, flags: CGEventFlags) -> Bool {
        keyCode == Int64(KeyCode.tab) && flags.contains(.maskCommand)
            && !flags.contains(.maskControl) && !flags.contains(.maskAlternate)
    }
}

private func commandTabCallback(
    _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let owner = Unmanaged<CommandTabTap>.fromOpaque(refcon).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        MainActor.assumeIsolated { owner.reenable() }
        return Unmanaged.passUnretained(event)
    }
    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
    guard CommandTabTap.isCommandTab(keyCode: keyCode, flags: event.flags) else { return Unmanaged.passUnretained(event) }
    if type == .keyDown {
        let backwards = event.flags.contains(.maskShift)
        // The tap's run loop source is on the main run loop.
        MainActor.assumeIsolated { owner.onCommandTab(backwards) }
    }
    // Swallow both key down and key up so the Dock never sees ⌘Tab.
    return nil
}
