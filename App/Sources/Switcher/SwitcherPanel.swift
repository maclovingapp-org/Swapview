import AppKit

/// The switcher's window: a borderless, non-activating panel. It takes keyboard focus without making
/// Swapview the active app, so the app you're in stays frontmost until you let go.
final class SwitcherPanel: NSPanel {
    init() {
        super.init(
            contentRect: CGRect(x: 0, y: 0, width: 520, height: 236),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        isFloatingPanel = true
        // Above full-screen apps and menus, like the system switcher.
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .none
        isReleasedWhenClosed = false
        acceptsMouseMovedEvents = true
        isMovable = false
        title = "Swapview"
        setAccessibilityLabel("Swapview")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
