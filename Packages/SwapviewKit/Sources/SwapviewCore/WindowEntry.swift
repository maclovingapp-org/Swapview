import CoreGraphics
import Foundation

/// A window server window number (`CGWindowID`).
public typealias WindowNumber = UInt32

/// Where a window is, as far as the switcher is concerned.
public enum WindowPlacement: String, Sendable, Codable, CaseIterable {
    /// On the current Space of one of the displays and not minimized.
    case visible
    /// Minimized into the Dock.
    case minimized
    /// Its app is hidden (⌘H).
    case hidden
    /// On another Space (including another app's full-screen Space).
    case otherSpace
}

/// One window the switcher can show.
public struct WindowEntry: Identifiable, Sendable, Hashable {
    public var id: WindowNumber
    public var pid: Int32
    public var bundleID: String?
    public var appName: String
    /// The window's title. Empty when the app doesn't give one (the caption then shows the app name).
    public var title: String
    /// Global frame, top-left origin (Quartz window services coordinates).
    public var frame: CGRect
    public var placement: WindowPlacement

    public init(
        id: WindowNumber, pid: Int32, bundleID: String?, appName: String, title: String,
        frame: CGRect, placement: WindowPlacement
    ) {
        self.id = id
        self.pid = pid
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.frame = frame
        self.placement = placement
    }

    /// The line people read first: the title, or the app name when the window has none.
    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appName : trimmed
    }

    /// A short word for a window that isn't simply visible, for the caption and VoiceOver.
    public var placementLabel: String? {
        switch placement {
        case .visible: nil
        case .minimized: "Minimized"
        case .hidden: "Hidden"
        case .otherSpace: "Other Space"
        }
    }

    /// What VoiceOver reads for the window.
    public var accessibilityDescription: String {
        var parts = [displayTitle]
        if displayTitle != appName { parts.append(appName) }
        if let placementLabel { parts.append(placementLabel) }
        return parts.joined(separator: ", ")
    }
}
