import CoreGraphics
import Foundation

/// What the switcher is showing.
public enum SwitcherScope: Sendable, Equatable {
    /// Every app's windows (the main shortcut).
    case allWindows
    /// One app's windows (the second shortcut), by process.
    case app(pid: Int32, name: String)
}

/// Applies the person's filters to the inventory.
public struct WindowFilter: Sendable {
    public var settings: SwapviewSettings
    /// The display the panel is on, in global top-left coordinates. Used when `displays == .current`.
    public var currentDisplay: CGRect?
    public var scope: SwitcherScope

    public init(settings: SwapviewSettings, currentDisplay: CGRect?, scope: SwitcherScope = .allWindows) {
        self.settings = settings
        self.currentDisplay = currentDisplay
        self.scope = scope
    }

    public func apply(_ entries: [WindowEntry]) -> [WindowEntry] {
        entries.filter(includes)
    }

    public func includes(_ entry: WindowEntry) -> Bool {
        if case let .app(pid, _) = scope, entry.pid != pid { return false }
        if let bundleID = entry.bundleID, settings.excludedBundleIDs.contains(bundleID) { return false }
        switch entry.placement {
        case .visible: break
        case .minimized: if !settings.includeMinimized { return false }
        case .hidden: if !settings.includeHidden { return false }
        case .otherSpace: if settings.spaces == .current { return false }
        }
        if settings.displays == .current, let display = currentDisplay, !Self.isMostlyOn(entry.frame, display: display) {
            return false
        }
        return true
    }

    /// A window belongs to the display that holds its centre, or failing that the largest part of it.
    static func isMostlyOn(_ frame: CGRect, display: CGRect) -> Bool {
        if display.contains(CGPoint(x: frame.midX, y: frame.midY)) { return true }
        let overlap = frame.intersection(display)
        guard !overlap.isNull, frame.width > 0, frame.height > 0 else { return false }
        return overlap.width * overlap.height >= frame.width * frame.height / 2
    }
}
