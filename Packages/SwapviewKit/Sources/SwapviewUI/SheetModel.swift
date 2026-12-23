import AppKit
import Observation
import SwapviewCore
import SwiftUI

/// A full-panel message instead of frames.
public enum SheetMessage: Equatable, Sendable {
    /// Accessibility isn't allowed: Swapview can't list or switch windows.
    case needsAccessibility
    /// Nothing to show; the reason says which filter hid what.
    case noWindows(reason: String)
    /// The filter matched nothing.
    case noMatches(query: String)

    public var title: String {
        switch self {
        case .needsAccessibility: "Swapview needs Accessibility"
        case .noWindows: "No windows to show"
        case let .noMatches(query): "Nothing matches “\(query)”"
        }
    }

    public var detail: String {
        switch self {
        case .needsAccessibility:
            "It uses Accessibility to list your windows and bring the one you pick to the front. Allow Swapview in Privacy & Security, then try again."
        case let .noWindows(reason): reason
        case .noMatches: "Delete letters to see more, or press Esc to clear the filter."
        }
    }

    public var actionTitle: String? {
        switch self {
        case .needsAccessibility: "Open Accessibility Settings"
        default: nil
        }
    }
}

/// Everything the contact sheet draws. The app's switcher controller owns it and changes it; the view only
/// reads it and reports pointer events back.
@MainActor
@Observable
public final class SheetModel {
    public var state: SwitcherState
    public var scope: SwitcherScope
    public var layout: SheetLayout
    public var metrics: SheetMetrics
    /// Window pictures are on (Screen Recording allowed and Settings › Pictures on).
    public var showsPictures: Bool
    /// Pictures that have arrived, by window.
    public var pictures: [WindowNumber: CGImage] = [:]
    /// App icons by process.
    public var icons: [Int32: NSImage] = [:]
    public var message: SheetMessage?
    /// A short note after an action that didn't work ("This window has no close button."), shown in the
    /// header for a moment.
    public var notice: String?
    /// The frame under the pointer.
    public var hoveredID: WindowNumber?
    public var textScale: CGFloat
    /// Whether the panel was opened with ⌘ (the Command-Tab takeover), for the key hints.
    public var holdSymbol: String

    // Pointer events, set by the controller.
    @ObservationIgnored public var onHover: (WindowNumber) -> Void = { _ in }
    @ObservationIgnored public var onClick: (WindowNumber) -> Void = { _ in }
    @ObservationIgnored public var onMessageAction: () -> Void = {}

    public init(
        state: SwitcherState, scope: SwitcherScope = .allWindows, layout: SheetLayout, metrics: SheetMetrics = SheetMetrics(),
        showsPictures: Bool, message: SheetMessage? = nil, textScale: CGFloat = 1, holdSymbol: String = "⌥"
    ) {
        self.state = state
        self.scope = scope
        self.layout = layout
        self.metrics = metrics
        self.showsPictures = showsPictures
        self.message = message
        self.textScale = textScale
        self.holdSymbol = holdSymbol
    }

    /// "All windows", "Safari windows".
    public var scopeTitle: String {
        switch scope {
        case .allWindows: "All windows"
        case let .app(_, name): "\(name) windows"
        }
    }

    /// The count after the filter: "14 windows", "1 window".
    public var countText: String {
        let count = state.visible.count
        return count == 1 ? "1 window" : "\(count) windows"
    }
}
