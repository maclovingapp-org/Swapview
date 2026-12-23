import AppKit
import ApplicationServices
import CoreGraphics
import SwapviewCore

/// The windows that exist right now, with the Accessibility element for each one Swapview can act on.
struct InventorySnapshot: Sendable {
    var entries: [WindowEntry]
    /// AX window elements by window number (windows on the current Space and minimized ones).
    var axWindows: [WindowNumber: AXRef]
    /// Titles seen in this snapshot, to remember for windows that later move to another Space.
    var titles: [WindowNumber: String]
    /// How long it took, for the 80 ms target.
    var duration: Duration

    static let empty = InventorySnapshot(entries: [], axWindows: [:], titles: [:], duration: .zero)
}

/// Where the switcher's windows come from: the live system, or generated fixtures in Debug.
protocol WindowSource: Sendable {
    func snapshot(apps: [AppRecord], knownTitles: [WindowNumber: String], ownPID: Int32) -> InventorySnapshot
}

/// Lists windows with public APIs only: `CGWindowListCopyWindowInfo` for every window and its number, and the
/// Accessibility API for titles, minimized state and the element to raise. See docs/CapabilityMatrix.md.
struct LiveWindowSource: WindowSource {
    func snapshot(apps: [AppRecord], knownTitles: [WindowNumber: String], ownPID: Int32) -> InventorySnapshot {
        let clock = ContinuousClock()
        let start = clock.now
        let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let records = list.compactMap(CGWindowRecord.init(dictionary:))
        let regular = Set(apps.filter(\.isRegular).map(\.pid))
        let pids = Array(Set(records.filter { $0.layer == 0 && $0.pid != ownPID }.map(\.pid)).intersection(regular))

        // One app at a time is slow when there are many; ask them in parallel (each call has a short timeout).
        let collected = Collector()
        DispatchQueue.concurrentPerform(iterations: pids.count) { index in
            let pid = pids[index]
            guard let windows = Self.axWindows(pid: pid) else { return }
            collected.add(pid: pid, windows: windows)
        }

        let ax = collected.records
        let entries = WindowInventory.assemble(cg: records, apps: apps, ax: ax, knownTitles: knownTitles, ownPID: ownPID)
        var refs: [WindowNumber: AXRef] = [:]
        var titles: [WindowNumber: String] = [:]
        for (pid, windows) in ax {
            let pairs = WindowInventory.match(ax: windows, cg: records.filter { $0.pid == pid })
            for window in windows where window.isSwitchable {
                guard let number = pairs[window.index], let ref = collected.refs[pid]?[window.index] else { continue }
                refs[number] = ref
                if !window.title.isEmpty { titles[number] = window.title }
            }
        }
        for record in records where record.name != nil { titles[record.number] = record.name }
        return InventorySnapshot(entries: entries, axWindows: refs, titles: titles, duration: clock.now - start)
    }

    /// The app's AX windows, or nil when it didn't answer (no permission, hung, or no AX support).
    static func axWindows(pid: pid_t) -> [(AXWindowRecord, AXRef)]? {
        let app = AXRef.application(pid)
        guard let value = app.value(kAXWindowsAttribute), let array = value as? [AnyObject] else { return nil }
        var result: [(AXWindowRecord, AXRef)] = []
        for (index, item) in array.enumerated() where CFGetTypeID(item) == AXUIElementGetTypeID() {
            let ref = AXRef(element: item as! AXUIElement)
            let attributes = ref.windowAttributes()
            guard let frame = attributes.frame else { continue }
            result.append((AXWindowRecord(
                pid: pid, index: index, title: attributes.title, frame: frame,
                subrole: attributes.subrole, isMinimized: attributes.minimized
            ), ref))
        }
        return result
    }

    /// The window number of an AX window (for the most-recent order), by matching its frame among the app's
    /// windows on screen.
    static func windowNumber(of window: AXRef, pid: pid_t) -> WindowNumber? {
        guard let frame = window.frame else { return nil }
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let records = list.compactMap(CGWindowRecord.init(dictionary:)).filter { $0.pid == pid }
        let record = AXWindowRecord(pid: pid, index: 0, title: "", frame: frame, subrole: "AXStandardWindow", isMinimized: false)
        return WindowInventory.match(ax: [record], cg: records)[0]
    }

    final class Collector: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var records: [Int32: [AXWindowRecord]] = [:]
        private(set) var refs: [Int32: [Int: AXRef]] = [:]

        func add(pid: Int32, windows: [(AXWindowRecord, AXRef)]) {
            lock.lock()
            defer { lock.unlock() }
            records[pid] = windows.map(\.0)
            refs[pid] = Dictionary(uniqueKeysWithValues: windows.map { ($0.0.index, $0.1) })
        }
    }
}

extension AppRecord {
    /// Running apps that can own switchable windows.
    @MainActor
    static func running() -> [AppRecord] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, !app.isTerminated else { return nil }
            return AppRecord(
                pid: app.processIdentifier, bundleID: app.bundleIdentifier,
                name: app.localizedName ?? app.bundleIdentifier ?? "App", isHidden: app.isHidden, isRegular: true
            )
        }
    }
}
