import AppKit
import ApplicationServices
import OSLog
import SwapviewCore
import SwapviewUI
import SwiftUI

/// Opens the contact sheet, routes keys, the pointer and the modifier release, and switches.
///
/// Timing (the brief's targets): the panel shows icons and titles as soon as the window list is read (target
/// 80 ms); pictures are captured only after it's on screen (target 300 ms for twenty) and never while closed.
@MainActor
final class SwitcherController {
    enum Kind: Equatable {
        case allWindows
        case currentApp
    }

    let model: SheetModel
    private let panel = SwitcherPanel()
    private let hosting: NSHostingView<ContactSheetView>
    private let tracker: ActivityTracker
    private let thumbnails = Thumbnails()
    private let source: WindowSource
    private let fixtures: Bool

    // Supplied by AppController.
    var settings: () -> SwapviewSettings = { SwapviewSettings() }
    var picturesAllowed: () -> Bool = { false }

    private(set) var isOpen = false
    private var isOpening = false
    private var kind: Kind = .allWindows
    private var holdModifiers: KeyShortcut.Modifiers = []
    private var pendingSteps = 0
    private var snapshot = InventorySnapshot.empty
    private var baseLayout = SheetLayout.compute(count: 0, available: .zero)
    private var monitors: [Any] = []
    /// Watches the held modifier while the panel is open in held mode. A non-activating panel doesn't always
    /// get the flagsChanged event for the release, and the global monitor needs Accessibility.
    private var holdTimer: Timer?
    private var resignObserver: NSObjectProtocol?
    private var mouseAtOpen: CGPoint = .zero
    private var icons: [Int32: NSImage] = [:]
    private var refreshTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private var openStart = ContinuousClock.now
    private let log = Logger(subsystem: "com.macloving.swapview", category: "switcher")
    private let signposter = OSSignposter(subsystem: "com.macloving.swapview", category: "PointsOfInterest")

    /// The last measurements, for `--verify` and docs.
    private(set) var lastOpenLatency: Duration?
    private(set) var lastPicturesLatency: Duration?
    private(set) var lastSnapshotDuration: Duration?

    init(tracker: ActivityTracker, source: WindowSource, fixtures: Bool) {
        self.tracker = tracker
        self.source = source
        self.fixtures = fixtures
        model = SheetModel(state: SwitcherState(entries: [], mode: .held), layout: baseLayout, showsPictures: false)
        hosting = NSHostingView(rootView: ContactSheetView(model: model))
        hosting.sizingOptions = []
        panel.contentView = hosting
        model.onHover = { [weak self] id in self?.hover(id) }
        model.onClick = { [weak self] id in self?.click(id) }
        model.onMessageAction = { [weak self] in self?.messageAction() }
        tracker.onWindowsChanged = { [weak self] in self?.refreshSoon() }
    }

    // MARK: - Opening

    /// A shortcut was pressed. `hold` is the shortcut's modifiers; letting go of them switches. `latched`
    /// opens a panel that stays until Return, a click or Escape (from the menu bar).
    func trigger(_ kind: Kind, backwards: Bool, hold: KeyShortcut.Modifiers, latched: Bool = false) {
        if isOpen {
            if kind != self.kind { return reopen(kind, backwards: backwards, hold: hold) }
            step(backwards: backwards)
            return
        }
        if isOpening {
            pendingSteps += backwards ? -1 : 1
            return
        }
        open(kind, backwards: backwards, hold: hold, latched: latched)
    }

    private func reopen(_ kind: Kind, backwards: Bool, hold: KeyShortcut.Modifiers) {
        close()
        open(kind, backwards: backwards, hold: hold, latched: false)
    }

    private func open(_ kind: Kind, backwards: Bool, hold: KeyShortcut.Modifiers, latched: Bool) {
        isOpening = true
        pendingSteps = 0
        self.kind = kind
        holdModifiers = hold
        openStart = ContinuousClock.now
        let interval = signposter.beginInterval("Open switcher")
        let settings = settings()
        let screen = targetScreen()
        let displayBounds = screen.map(Self.globalBounds(of:))
        let metrics = SheetMetrics.forTextScale(settings.textSize.scale)
        let available = screen.map { CGSize(width: $0.visibleFrame.width * 0.9, height: $0.visibleFrame.height * 0.84) }
            ?? CGSize(width: 1200, height: 800)

        if !fixtures, !Permissions.accessibilityAllowed {
            present(entries: [], message: .needsAccessibility, latched: latched, backwards: backwards, metrics: metrics,
                    available: available, screen: screen, scope: .allWindows, settings: settings)
            signposter.endInterval("Open switcher", interval)
            return
        }

        let apps = fixtures ? [] : AppRecord.running()
        let known = tracker.knownTitles
        let source = source
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let frontPID = fixtures ? nil : NSWorkspace.shared.frontmostApplication?.processIdentifier
        let frontName = NSWorkspace.shared.frontmostApplication?.localizedName ?? "This app"
        Task {
            let snapshot = await Task.detached(priority: .userInitiated) {
                source.snapshot(apps: apps, knownTitles: known, ownPID: ownPID)
            }.value
            guard isOpening else { return }
            self.snapshot = snapshot
            lastSnapshotDuration = snapshot.duration
            if !fixtures { tracker.absorb(snapshot) }
            var scope = SwitcherScope.allWindows
            if kind == .currentApp {
                let pid = frontPID ?? snapshot.entries.first?.pid ?? 0
                let name = snapshot.entries.first { $0.pid == pid }?.appName ?? frontName
                scope = .app(pid: pid, name: name)
            }
            let ordered = fixtures ? snapshot.entries : tracker.mru.sorted(snapshot.entries)
            let entries = WindowFilter(settings: settings, currentDisplay: displayBounds, scope: scope).apply(ordered)
            let message: SheetMessage? = entries.isEmpty ? .noWindows(reason: emptyReason(snapshot.entries, settings: settings, scope: scope)) : nil

            // Let go already (a quick tap): switch straight to the previous window without showing anything.
            if !latched, !modifiersHeld(hold), entries.count > 1 {
                var state = SwitcherState(entries: entries, mode: .held, backwards: backwards)
                applySteps(&state, columns: 1)
                isOpening = false
                signposter.endInterval("Open switcher", interval)
                if let selected = state.selected { switchTo(selected) }
                return
            }
            present(entries: entries, message: message, latched: latched, backwards: backwards, metrics: metrics,
                    available: available, screen: screen, scope: scope, settings: settings)
            signposter.endInterval("Open switcher", interval)
        }
    }

    private func present(
        entries: [WindowEntry], message: SheetMessage?, latched: Bool, backwards: Bool, metrics: SheetMetrics,
        available: CGSize, screen: NSScreen?, scope: SwitcherScope, settings: SwapviewSettings
    ) {
        var state = SwitcherState(entries: entries, mode: latched ? .latched : .held, backwards: backwards)
        baseLayout = SheetLayout.compute(count: message == nil ? entries.count : 0, available: available, metrics: metrics)
        applySteps(&state, columns: baseLayout.columns)

        model.state = state
        model.scope = scope
        model.metrics = metrics
        model.layout = baseLayout
        model.message = message
        model.notice = nil
        model.hoveredID = nil
        model.textScale = settings.textSize.scale
        model.holdSymbol = holdModifiers.contains(.command) ? "⌘" : "⌥"
        model.icons = iconsFor(entries)
        let pictures = picturesAllowed() && settings.showThumbnails
        model.showsPictures = pictures
        model.pictures = pictures ? (fixtures ? Fixtures.pictures(for: entries) : thumbnails.cached(entries.map(\.id))) : [:]

        let size = baseLayout.panelSize
        let frame = screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        panel.setFrame(
            CGRect(x: (frame.midX - size.width / 2).rounded(), y: (frame.midY - size.height / 2).rounded(), width: size.width, height: size.height),
            display: false
        )
        hosting.frame = CGRect(origin: .zero, size: size)
        mouseAtOpen = NSEvent.mouseLocation
        installMonitors()
        panel.alphaValue = 1
        panel.makeKeyAndOrderFront(nil)
        isOpen = true
        isOpening = false
        lastOpenLatency = ContinuousClock.now - openStart
        log.debug("Switcher open: \(entries.count) windows in \(self.lastOpenLatency?.description ?? "?")")
        announceOpen()

        if pictures, !fixtures, message == nil {
            // After the panel is on screen, never before.
            DispatchQueue.main.async { [weak self] in self?.capturePictures() }
        }
        // Released during the snapshot with nothing to switch to.
        if !latched, !modifiersHeld(holdModifiers), message != nil {
            close()
        }
    }

    private func applySteps(_ state: inout SwitcherState, columns: Int) {
        for _ in 0..<abs(pendingSteps) {
            pendingSteps > 0 ? state.selectNext() : state.selectPrevious()
        }
        pendingSteps = 0
    }

    private func emptyReason(_ all: [WindowEntry], settings: SwapviewSettings, scope: SwitcherScope) -> String {
        if case let .app(_, name) = scope { return "\(name) has no windows to switch to." }
        if all.isEmpty { return "There are no app windows open." }
        if settings.spaces == .current, all.contains(where: { $0.placement == .otherSpace }) {
            return "Every window is on another Space. Choose All Spaces in Settings › Windows to see them."
        }
        if settings.displays == .current { return "Every window is on another display. Choose All Displays in Settings › Windows." }
        return "Your filters in Settings hide every open window."
    }

    // MARK: - Pictures

    private func capturePictures() {
        guard isOpen else { return }
        let scale = panel.backingScaleFactor
        let width = Int((model.layout.frameWidth * scale).rounded())
        // The selection and its neighbours first.
        var windows = model.state.visible
        if let index = model.state.selectedIndex {
            windows = Array(windows[index...]) + Array(windows[..<index])
        }
        picturesExpected = windows.filter { $0.placement != .minimized }.count
        picturesArrived = 0
        thumbnails.capture(windows, pixelWidth: width) { [weak self] id, image in
            guard let self, self.isOpen else { return }
            self.model.pictures[id] = image
            self.picturesArrived += 1
            if self.picturesArrived == self.picturesExpected { self.lastPicturesLatency = ContinuousClock.now - self.openStart }
        }
    }

    private var picturesExpected = 0
    private var picturesArrived = 0

    // MARK: - Keys and pointer

    private func installMonitors() {
        removeMonitors()
        if let keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown], handler: { [weak self] event in
            guard let self, self.isOpen else { return event }
            self.handleKey(event)
            return nil
        }) { monitors.append(keys) }
        if let flags = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged], handler: { [weak self] event in
            guard let self, self.isOpen else { return event }
            self.handleFlags(event)
            return event
        }) { monitors.append(flags) }
        // If the modifier is released while another app has key focus, catch it here.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged], handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handleFlags(event) }
        }) { monitors.append(global) }
        if model.state.mode == .held, !holdModifiers.isEmpty {
            let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkHold() }
            }
            RunLoop.main.add(timer, forMode: .common)
            holdTimer = timer
        }
        resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            // Clicked into another app: give up without switching.
            MainActor.assumeIsolated {
                guard let self, self.isOpen else { return }
                self.close()
            }
        }
    }

    private func removeMonitors() {
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
        monitors.removeAll()
        holdTimer?.invalidate()
        holdTimer = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
    }

    func handleKey(_ event: NSEvent) {
        let modifiers = Self.modifiers(event.modifierFlags)
        let command = SwitcherKeys.command(
            keyCode: event.keyCode, characters: event.charactersIgnoringModifiers,
            modifiers: modifiers, mode: model.state.mode
        )
        apply(command)
    }

    /// Runs a command; also used by `--verify` in Debug.
    func apply(_ command: SwitcherCommand) {
        guard isOpen else { return }
        let before = model.state.selectedID
        switch command {
        case .next: model.state.selectNext()
        case .previous: model.state.selectPrevious()
        case let .move(direction): model.state.move(direction, columns: model.layout.columns)
        case .first: model.state.selectFirst()
        case .last: model.state.selectLast()
        case .commit: commit()
        case .escape:
            if model.state.query.isEmpty { close() } else { model.state.clearQuery(); filterChanged() }
        case let .type(text):
            guard model.message == nil || model.message == .noMatches(query: model.state.query) else { return }
            model.state.type(text)
            filterChanged()
        case .deleteBackward:
            model.state.deleteBackward()
            filterChanged()
        case .startFilter:
            model.state.mode = .latched
        case let .perform(action): perform(action)
        case .ignore: break
        }
        if isOpen, model.state.selectedID != before { announceSelection() }
    }

    private func filterChanged() {
        model.layout = baseLayout.refitted(count: model.state.visible.count)
        if model.state.visible.isEmpty, !model.state.query.isEmpty {
            model.message = .noMatches(query: model.state.query)
        } else if case .noMatches = model.message {
            model.message = nil
        }
    }

    private func handleFlags(_ event: NSEvent) {
        guard isOpen, model.state.mode == .held else { return }
        if !Self.modifiers(event.modifierFlags).isSuperset(of: holdModifiers) {
            if model.message != nil { close() } else { commit() }
        }
    }

    private func checkHold() {
        guard isOpen, model.state.mode == .held else {
            holdTimer?.invalidate()
            holdTimer = nil
            return
        }
        if !modifiersHeld(holdModifiers) {
            if model.message != nil { close() } else { commit() }
        }
    }

    /// The modifiers held right now, from the session's event state (no permission needed).
    private func modifiersHeld(_ hold: KeyShortcut.Modifiers) -> Bool {
        guard !hold.isEmpty else { return true }
        let flags = CGEventSource.flagsState(.combinedSessionState)
        var held: KeyShortcut.Modifiers = []
        if flags.contains(.maskControl) { held.insert(.control) }
        if flags.contains(.maskAlternate) { held.insert(.option) }
        if flags.contains(.maskShift) { held.insert(.shift) }
        if flags.contains(.maskCommand) { held.insert(.command) }
        return held.isSuperset(of: hold)
    }

    static func modifiers(_ flags: NSEvent.ModifierFlags) -> KeyShortcut.Modifiers {
        var modifiers: KeyShortcut.Modifiers = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        return modifiers
    }

    private func step(backwards: Bool) {
        apply(backwards ? .previous : .next)
    }

    private func hover(_ id: WindowNumber) {
        // The panel can open under a resting pointer: only a pointer that has moved selects.
        let location = NSEvent.mouseLocation
        guard hypot(location.x - mouseAtOpen.x, location.y - mouseAtOpen.y) > 3 else { return }
        model.hoveredID = id
        let before = model.state.selectedID
        model.state.select(id)
        if before != id { announceSelection() }
    }

    private func click(_ id: WindowNumber) {
        model.state.select(id)
        commit()
    }

    private func messageAction() {
        switch model.message {
        case .needsAccessibility:
            close()
            Permissions.openAccessibilitySettings()
        default: break
        }
    }

    // MARK: - Switching and actions

    func commit() {
        guard isOpen else { return }
        let selected = model.message == nil ? model.state.selected : nil
        close()
        if let selected { switchTo(selected) }
    }

    private func switchTo(_ entry: WindowEntry) {
        tracker.touch(entry.id)
        guard !fixtures else {
            log.info("Fixture switch to window \(entry.id)")
            lastSwitched = entry.id
            return
        }
        let window = snapshot.axWindows[entry.id]
        Task {
            let raised = await WindowActions.focus(entry, window: window)
            if !raised { await raiseAfterSpaceChange(entry) }
        }
    }

    /// The window the last switch went to (fixture mode and `--verify`).
    private(set) var lastSwitched: WindowNumber?

    private func raiseAfterSpaceChange(_ entry: WindowEntry) async {
        let center = NSWorkspace.shared.notificationCenter
        let changes = center.notifications(named: NSWorkspace.activeSpaceDidChangeNotification)
        // Wait for the Space to change (or give up after a moment if macOS stayed on this Space).
        let waiter = Task { for await _ in changes { return } }
        let timeout = Task { try? await Task.sleep(for: .milliseconds(900)); waiter.cancel() }
        await waiter.value
        timeout.cancel()
        // The Space animation has to finish before the window's AX element appears.
        try? await Task.sleep(for: .milliseconds(250))
        let raised = await Task.detached { WindowActions.raiseAfterSpaceChange(entry) }.value
        if !raised { log.info("Window on another Space couldn't be raised; its app was activated instead.") }
    }

    private func perform(_ action: WindowAction) {
        guard model.message == nil, let entry = model.state.selected else { return }
        if fixtures {
            simulate(action, on: entry)
            return
        }
        let window = snapshot.axWindows[entry.id]
        Task {
            let outcome = await WindowActions.perform(action, on: entry, window: window)
            switch outcome {
            case .done:
                switch action {
                case .minimize:
                    var updated = entry
                    updated.placement = .minimized
                    model.state.update(updated)
                    if !settings().includeMinimized { model.state.remove([entry.id]); filterChanged() }
                case .hide:
                    for var other in model.state.entries where other.pid == entry.pid {
                        other.placement = .hidden
                        model.state.update(other)
                    }
                    if !settings().includeHidden { model.state.remove(Set(model.state.entries.filter { $0.pid == entry.pid }.map(\.id))); filterChanged() }
                case .close, .quit:
                    // The window or app goes when it's ready (after any unsaved-changes prompt).
                    refreshSoon()
                }
            case let .failed(reason):
                show(notice: reason)
            }
        }
    }

    private func simulate(_ action: WindowAction, on entry: WindowEntry) {
        switch action {
        case .close: model.state.remove([entry.id])
        case .quit: model.state.remove(Set(model.state.entries.filter { $0.pid == entry.pid }.map(\.id)))
        case .minimize:
            var updated = entry
            updated.placement = .minimized
            model.state.update(updated)
        case .hide:
            for var other in model.state.entries where other.pid == entry.pid {
                other.placement = .hidden
                model.state.update(other)
            }
        }
        filterChanged()
    }

    private func show(notice: String) {
        model.notice = notice
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled { self?.model.notice = nil }
        }
    }

    /// Re-reads the windows shortly after something closed (debounced).
    private func refreshSoon() {
        guard isOpen, !fixtures else { return }
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    private func refresh() async {
        guard isOpen else { return }
        let apps = AppRecord.running()
        let known = tracker.knownTitles
        let source = source
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let snapshot = await Task.detached { source.snapshot(apps: apps, knownTitles: known, ownPID: ownPID) }.value
        guard isOpen else { return }
        self.snapshot = snapshot
        tracker.absorb(snapshot)
        let screen = targetScreen()
        let filter = WindowFilter(settings: settings(), currentDisplay: screen.map(Self.globalBounds(of:)), scope: model.scope)
        let existing = Set(model.state.entries.map(\.id))
        // Keep the panel's order; windows that appeared meanwhile go at the end.
        let fresh = filter.apply(tracker.mru.sorted(snapshot.entries))
        let freshIDs = Set(fresh.map(\.id))
        let kept = model.state.entries.compactMap { old in fresh.first { $0.id == old.id } }
        let added = fresh.filter { !existing.contains($0.id) }
        model.state.replaceEntries(kept + added)
        model.icons = iconsFor(model.state.entries)
        thumbnails.prune(keeping: freshIDs.union(existing))
        filterChanged()
        if model.state.entries.isEmpty {
            model.message = .noWindows(reason: emptyReason(snapshot.entries, settings: settings(), scope: model.scope))
        }
    }

    // MARK: - Closing

    func close() {
        guard isOpen || isOpening else { return }
        isOpen = false
        isOpening = false
        removeMonitors()
        thumbnails.cancel()
        refreshTask?.cancel()
        panel.orderOut(nil)
        model.hoveredID = nil
    }

    // MARK: - Helpers

    private func iconsFor(_ entries: [WindowEntry]) -> [Int32: NSImage] {
        if fixtures { return Fixtures.icons(for: entries) }
        var result: [Int32: NSImage] = [:]
        for entry in entries where result[entry.pid] == nil {
            if let icon = icons[entry.pid] ?? NSRunningApplication(processIdentifier: entry.pid)?.icon {
                icons[entry.pid] = icon
                result[entry.pid] = icon
            }
        }
        return result
    }

    /// The display you're working on: the one holding the front window, or else the one with the pointer.
    private func targetScreen() -> NSScreen? {
        if !fixtures, Permissions.accessibilityAllowed, let front = NSWorkspace.shared.frontmostApplication,
           let window = AXRef.application(front.processIdentifier).element(kAXFocusedWindowAttribute), let frame = window.frame {
            let center = CGPoint(x: frame.midX, y: frame.midY)
            if let screen = NSScreen.screens.first(where: { Self.globalBounds(of: $0).contains(center) }) { return screen }
        }
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    /// A screen's frame in global top-left coordinates (the window server's).
    static func globalBounds(of screen: NSScreen) -> CGRect {
        if let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return CGDisplayBounds(CGDirectDisplayID(number.uint32Value))
        }
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        return CGRect(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY, width: screen.frame.width, height: screen.frame.height)
    }

    // MARK: - VoiceOver

    private func announceOpen() {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        if let message = model.message {
            announce("\(message.title). \(message.detail)")
        } else if let selected = model.state.selected, let position = model.state.positionDescription {
            announce("Swapview, \(model.countText). \(selected.accessibilityDescription), \(position)")
        }
    }

    private func announceSelection() {
        guard NSWorkspace.shared.isVoiceOverEnabled, let selected = model.state.selected, let position = model.state.positionDescription else { return }
        announce("\(selected.accessibilityDescription), \(position)")
    }

    private func announce(_ text: String) {
        NSAccessibility.post(element: panel, notification: .announcementRequested, userInfo: [
            .announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    // MARK: - Debug

    #if DEBUG
    var debugState: [String: Any] {
        [
            "open": isOpen, "count": model.state.visible.count, "selected": model.state.selectedID.map { Int($0) } ?? -1,
            "query": model.state.query, "mode": model.state.mode == .held ? "held" : "latched",
            "columns": model.layout.columns, "frameWidth": Double(model.layout.frameWidth), "scrolls": model.layout.scrolls,
            "pictures": model.pictures.count, "message": model.message?.title ?? "",
            "openMs": lastOpenLatency.map(Self.milliseconds) ?? -1, "picturesMs": lastPicturesLatency.map(Self.milliseconds) ?? -1,
            "snapshotMs": lastSnapshotDuration.map(Self.milliseconds) ?? -1, "lastSwitched": lastSwitched.map { Int($0) } ?? -1,
            "panel": NSStringFromRect(panel.frame), "panelVisible": panel.isVisible, "panelKey": panel.isKeyWindow,
        ]
    }

    static func milliseconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
    }

    var panelWindowNumber: Int { panel.windowNumber }
    var panelWindow: NSWindow { panel }
    #endif
}
