import CoreGraphics
import Foundation

/// One entry of `CGWindowListCopyWindowInfo`, parsed.
public struct CGWindowRecord: Sendable, Hashable {
    public var number: WindowNumber
    public var pid: Int32
    public var ownerName: String
    /// `kCGWindowName`. Only present for other apps' windows when Swapview has Screen Recording.
    public var name: String?
    public var bounds: CGRect
    public var layer: Int
    public var alpha: Double
    public var isOnScreen: Bool

    public init(
        number: WindowNumber, pid: Int32, ownerName: String, name: String?, bounds: CGRect,
        layer: Int, alpha: Double, isOnScreen: Bool
    ) {
        self.number = number
        self.pid = pid
        self.ownerName = ownerName
        self.name = name
        self.bounds = bounds
        self.layer = layer
        self.alpha = alpha
        self.isOnScreen = isOnScreen
    }

    /// Parses one window dictionary. Keys are the `kCGWindow…` constants' string values, so this works on
    /// the live list and on fixtures alike. Returns nil for entries without a number, owner or bounds.
    public init?(dictionary: [String: Any]) {
        guard
            let number = (dictionary["kCGWindowNumber"] as? NSNumber)?.uint32Value,
            let pid = (dictionary["kCGWindowOwnerPID"] as? NSNumber)?.int32Value,
            let boundsDictionary = dictionary["kCGWindowBounds"] as? [String: Any],
            let bounds = Self.rect(from: boundsDictionary)
        else { return nil }
        self.number = number
        self.pid = pid
        ownerName = dictionary["kCGWindowOwnerName"] as? String ?? ""
        let name = dictionary["kCGWindowName"] as? String
        self.name = (name?.isEmpty ?? true) ? nil : name
        self.bounds = bounds
        layer = (dictionary["kCGWindowLayer"] as? NSNumber)?.intValue ?? 0
        alpha = (dictionary["kCGWindowAlpha"] as? NSNumber)?.doubleValue ?? 1
        isOnScreen = (dictionary["kCGWindowIsOnscreen"] as? NSNumber)?.boolValue ?? false
    }

    static func rect(from dictionary: [String: Any]) -> CGRect? {
        func value(_ key: String) -> CGFloat? { (dictionary[key] as? NSNumber).map { CGFloat($0.doubleValue) } }
        guard let x = value("X"), let y = value("Y"), let width = value("Width"), let height = value("Height") else {
            return nil
        }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    /// A normal document or app window: layer 0, visible, and big enough to be a real window.
    public var looksLikeAppWindow: Bool {
        layer == 0 && alpha > 0.01 && bounds.width >= WindowInventory.minimumSize.width
            && bounds.height >= WindowInventory.minimumSize.height
    }
}

/// A window as the Accessibility API reports it (current Space only, plus minimized windows).
public struct AXWindowRecord: Sendable, Hashable {
    public var pid: Int32
    /// Position in the app's `AXWindows` list (front to back).
    public var index: Int
    public var title: String
    public var frame: CGRect
    public var subrole: String?
    public var isMinimized: Bool

    public init(pid: Int32, index: Int, title: String, frame: CGRect, subrole: String?, isMinimized: Bool) {
        self.pid = pid
        self.index = index
        self.title = title
        self.frame = frame
        self.subrole = subrole
        self.isMinimized = isMinimized
    }

    /// Standard windows and dialogs; not palettes, sheets, popovers or system dialogs.
    public var isSwitchable: Bool {
        guard let subrole else { return false }
        return subrole == "AXStandardWindow" || subrole == "AXDialog"
    }
}

/// A running app with windows worth showing.
public struct AppRecord: Sendable, Hashable {
    public var pid: Int32
    public var bundleID: String?
    public var name: String
    public var isHidden: Bool
    /// `NSApplication.ActivationPolicy.regular`: apps in the Dock. Agents and background apps are skipped.
    public var isRegular: Bool

    public init(pid: Int32, bundleID: String?, name: String, isHidden: Bool, isRegular: Bool) {
        self.pid = pid
        self.bundleID = bundleID
        self.name = name
        self.isHidden = isHidden
        self.isRegular = isRegular
    }
}

/// Joins the window server's list with the Accessibility API's, without private calls.
///
/// The Accessibility API only reports windows on the current Space (and minimized ones), and the window
/// server only reports titles with Screen Recording. Windows are paired within each app by their frame, which
/// both APIs give in the same global, top-left coordinates; windows with identical frames are paired in
/// front-to-back order.
public enum WindowInventory {
    public static let minimumSize = CGSize(width: 80, height: 50)

    /// Pairs each AX window with a window server window. Returns `[AX index: window number]` per app.
    public static func match(ax: [AXWindowRecord], cg: [CGWindowRecord], tolerance: CGFloat = 2) -> [Int: WindowNumber] {
        var result: [Int: WindowNumber] = [:]
        var taken = Set<WindowNumber>()
        let candidates = cg.filter { $0.layer == 0 }
        // Exact frames first, then the closest frame for windows mid-animation.
        for window in ax.sorted(by: { $0.index < $1.index }) {
            if let exact = candidates.first(where: {
                !taken.contains($0.number) && $0.pid == window.pid && $0.bounds.isClose(to: window.frame, tolerance: tolerance)
            }) {
                result[window.index] = exact.number
                taken.insert(exact.number)
            }
        }
        for window in ax.sorted(by: { $0.index < $1.index }) where result[window.index] == nil {
            let sameApp = candidates.filter { !taken.contains($0.number) && $0.pid == window.pid }
            if let nearest = sameApp.min(by: { $0.bounds.distance(to: window.frame) < $1.bounds.distance(to: window.frame) }),
               nearest.bounds.size.isClose(to: window.frame.size, tolerance: 24) {
                result[window.index] = nearest.number
                taken.insert(nearest.number)
            }
        }
        return result
    }

    /// Builds the list of switchable windows, in the window server's front-to-back order.
    ///
    /// - Parameters:
    ///   - cg: every window (`kCGWindowListOptionAll`), front to back.
    ///   - apps: running regular apps.
    ///   - ax: each app's AX windows; an app missing here (no AX access, or it didn't answer) only gets
    ///     windows the window server shows on screen.
    ///   - knownTitles: titles Swapview saw earlier (for windows now on another Space, where AX can't see them).
    ///   - ownPID: Swapview itself, never listed.
    public static func assemble(
        cg: [CGWindowRecord], apps: [AppRecord], ax: [Int32: [AXWindowRecord]],
        knownTitles: [WindowNumber: String], ownPID: Int32
    ) -> [WindowEntry] {
        let appsByPID = Dictionary(apps.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })
        var placementAndTitle: [WindowNumber: (WindowPlacement, String)] = [:]

        for (pid, windows) in ax {
            guard let app = appsByPID[pid] else { continue }
            let pairs = match(ax: windows, cg: cg.filter { $0.pid == pid })
            for window in windows where window.isSwitchable {
                guard let number = pairs[window.index] else { continue }
                let placement: WindowPlacement = window.isMinimized ? .minimized : (app.isHidden ? .hidden : .visible)
                placementAndTitle[number] = (placement, window.title)
            }
        }

        var entries: [WindowEntry] = []
        var seen = Set<WindowNumber>()
        for record in cg where record.pid != ownPID && record.looksLikeAppWindow && !seen.contains(record.number) {
            guard let app = appsByPID[record.pid], app.isRegular else { continue }
            let title: String
            let placement: WindowPlacement
            if let paired = placementAndTitle[record.number] {
                (placement, title) = paired
            } else if ax[record.pid] != nil {
                // AX answered for this app but doesn't list the window: it's on another Space, or it's not a
                // real window (an overlay, a hidden helper). Keep it only if we know it's a real window: it
                // has a title from the window server, or Swapview saw it as a real window before.
                guard !record.isOnScreen else { continue }
                guard let known = record.name ?? knownTitles[record.number] else { continue }
                title = known
                placement = app.isHidden ? .hidden : .otherSpace
            } else {
                // No AX answer for this app: fall back to what the window server shows on screen.
                guard record.isOnScreen || app.isHidden else { continue }
                title = record.name ?? knownTitles[record.number] ?? ""
                placement = app.isHidden ? .hidden : .visible
            }
            seen.insert(record.number)
            entries.append(WindowEntry(
                id: record.number, pid: record.pid, bundleID: app.bundleID, appName: app.name,
                title: title, frame: record.bounds, placement: placement
            ))
        }
        return entries
    }
}

extension CGRect {
    func isClose(to other: CGRect, tolerance: CGFloat) -> Bool {
        abs(minX - other.minX) <= tolerance && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }

    func distance(to other: CGRect) -> CGFloat {
        abs(minX - other.minX) + abs(minY - other.minY) + abs(width - other.width) + abs(height - other.height)
    }
}

extension CGSize {
    func isClose(to other: CGSize, tolerance: CGFloat) -> Bool {
        abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }
}
