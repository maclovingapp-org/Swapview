import AppKit
import ApplicationServices
import SwapviewCore

/// Keeps the most-recently-used order of windows across all apps, from app activations and each app's
/// focused-window notifications (`AXObserver`). Event driven: nothing runs while you aren't switching windows.
@MainActor
final class ActivityTracker {
    private(set) var mru = MRUList()
    /// Titles of windows seen before, so a window that moves to another Space keeps its name.
    private(set) var knownTitles: [WindowNumber: String] = [:]
    private var observers: [pid_t: AXObserver] = [:]
    private var workspaceTokens: [NSObjectProtocol] = []
    private let ownPID = ProcessInfo.processInfo.processIdentifier
    /// Called when a window closes or an app quits while the switcher may be open.
    var onWindowsChanged: () -> Void = {}

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        workspaceTokens = [
            center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                MainActor.assumeIsolated { if let pid { self?.appActivated(pid) } }
            },
            center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                let pid = app?.processIdentifier
                let regular = app?.activationPolicy == .regular
                MainActor.assumeIsolated { if let pid, regular { self?.observe(pid) } }
            },
            center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
                let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                MainActor.assumeIsolated {
                    if let pid { self?.stopObserving(pid) }
                    self?.onWindowsChanged()
                }
            },
        ]
        seedFromScreenOrder()
        observeRunningApps()
    }

    /// Call when Accessibility is granted: observers made without it receive nothing.
    func observeRunningApps() {
        guard AXIsProcessTrusted() else { return }
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != ownPID {
            observe(app.processIdentifier)
        }
        if let front = NSWorkspace.shared.frontmostApplication?.processIdentifier { appActivated(front) }
    }

    /// Windows on screen, front to back, are the best first guess at recent use.
    private func seedFromScreenOrder() {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let numbers = list.compactMap(CGWindowRecord.init(dictionary:)).filter { $0.layer == 0 && $0.pid != ownPID }.map(\.number)
        mru.seed(numbers)
    }

    /// Records a snapshot: new windows join behind the known ones; gone ones are forgotten.
    func absorb(_ snapshot: InventorySnapshot) {
        mru.seed(snapshot.entries.map(\.id))
        let existing = Set(snapshot.entries.map(\.id))
        mru.prune(keeping: existing)
        for (number, title) in snapshot.titles { knownTitles[number] = title }
        if knownTitles.count > 1500 {
            knownTitles = knownTitles.filter { existing.contains($0.key) }
        }
    }

    func touch(_ number: WindowNumber) { mru.touch(number) }

    // MARK: Accessibility notifications

    private func observe(_ pid: pid_t) {
        guard observers[pid] == nil, pid != ownPID, AXIsProcessTrusted() else { return }
        var observer: AXObserver?
        guard AXObserverCreate(pid, activityCallback, &observer) == .success, let observer else { return }
        let app = AXRef.application(pid)
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        for notification in [kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification, kAXWindowCreatedNotification, kAXUIElementDestroyedNotification, kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification] {
            AXObserverAddNotification(observer, app.element, notification as CFString, refcon)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        observers[pid] = observer
    }

    private func stopObserving(_ pid: pid_t) {
        guard let observer = observers.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
    }

    fileprivate func handle(ref: AXRef, notification: String) {
        switch notification {
        case kAXUIElementDestroyedNotification, kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification:
            onWindowsChanged()
        default:
            guard let pid = ref.pid else { return }
            // The focused-window notification carries the window; the others may carry the app.
            let window = ref.string(kAXRoleAttribute) == kAXWindowRole ? ref : AXRef.application(pid).element(kAXFocusedWindowAttribute)
            guard let window else { return }
            record(window, pid: pid)
        }
    }

    private func appActivated(_ pid: pid_t) {
        guard pid != ownPID, AXIsProcessTrusted() else { return }
        if observers[pid] == nil, NSRunningApplication(processIdentifier: pid)?.activationPolicy == .regular { observe(pid) }
        if let window = AXRef.application(pid).element(kAXFocusedWindowAttribute) {
            record(window, pid: pid)
        }
    }

    private func record(_ window: AXRef, pid: pid_t) {
        guard let number = LiveWindowSource.windowNumber(of: window, pid: pid) else { return }
        mru.touch(number)
        if let title = window.string(kAXTitleAttribute), !title.isEmpty { knownTitles[number] = title }
    }
}

private func activityCallback(_ observer: AXObserver, _ element: AXUIElement, _ notification: CFString, _ refcon: UnsafeMutableRawPointer?) {
    guard let refcon else { return }
    let tracker = Unmanaged<ActivityTracker>.fromOpaque(refcon).takeUnretainedValue()
    let name = notification as String
    let ref = AXRef(element: element)
    // Observers are on the main run loop.
    MainActor.assumeIsolated {
        tracker.handle(ref: ref, notification: name)
    }
}
