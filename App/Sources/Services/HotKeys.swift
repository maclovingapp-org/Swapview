import Carbon.HIToolbox
import SwapviewCore

/// Global shortcuts with Carbon's `RegisterEventHotKey`: no permission needed (Input Monitoring is not
/// required for registered hot keys). Each shortcut is registered with and without Shift, so Shift reverses.
@MainActor
final class HotKeys {
    enum Action: UInt32 {
        case allForward = 1
        case allBackward
        case appForward
        case appBackward
    }

    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    var onPress: (Action) -> Void = { _ in }

    /// Registers both shortcuts. Returns the shortcuts macOS refused (another app has them).
    @discardableResult
    func register(switchShortcut: KeyShortcut, appShortcut: KeyShortcut) -> [ShortcutFailure] {
        unregister()
        installHandler()
        var failures: [ShortcutFailure] = []
        if !add(switchShortcut, forward: .allForward, backward: .allBackward) { failures.append(.switchWindows) }
        if !add(appShortcut, forward: .appForward, backward: .appBackward) { failures.append(.appWindows) }
        return failures
    }

    enum ShortcutFailure { case switchWindows, appWindows }

    func unregister() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
    }

    private func add(_ shortcut: KeyShortcut, forward: Action, backward: Action) -> Bool {
        var ok = register(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers, id: forward.rawValue)
        if !shortcut.modifiers.contains(.shift) {
            ok = register(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers.union(.shift), id: backward.rawValue) && ok
        }
        return ok
    }

    private func register(keyCode: UInt16, modifiers: KeyShortcut.Modifiers, id: UInt32) -> Bool {
        var carbon: UInt32 = 0
        if modifiers.contains(.command) { carbon |= UInt32(cmdKey) }
        if modifiers.contains(.option) { carbon |= UInt32(optionKey) }
        if modifiers.contains(.control) { carbon |= UInt32(controlKey) }
        if modifiers.contains(.shift) { carbon |= UInt32(shiftKey) }
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x5357_5056), id: id) // 'SWPV'
        let status = RegisterEventHotKey(UInt32(keyCode), carbon, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        return true
    }

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), hotKeyCallback, 1, &spec, refcon, &handler)
    }

    fileprivate func fire(_ id: UInt32) {
        guard let action = Action(rawValue: id) else { return }
        onPress(action)
    }
}

private func hotKeyCallback(_ next: EventHandlerCallRef?, _ event: EventRef?, _ refcon: UnsafeMutableRawPointer?) -> OSStatus {
    guard let event, let refcon else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
    )
    guard status == noErr else { return status }
    let hotKeys = Unmanaged<HotKeys>.fromOpaque(refcon).takeUnretainedValue()
    let id = hotKeyID.id
    // Carbon delivers hot keys on the main thread.
    MainActor.assumeIsolated { hotKeys.fire(id) }
    return noErr
}
