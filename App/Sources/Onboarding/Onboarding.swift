import AppKit
import MaclovingOnboarding
import SwapviewCore
import SwapviewUI
import SwiftUI

/// First-run onboarding, built with the shared MaclovingOnboarding template in Swapview's own look (its
/// paper, ink and grease-pencil red, and Instrument Sans, which the app already bundles). Four pages, one job
/// each: what it does, the required permission, the optional one, how to start.
@MainActor
enum Onboarding {
    static func showIfNeeded() {
        MaclovingOnboarding.showIfNeeded(style: style) { pages() }
    }

    static func show() {
        MaclovingOnboarding.show(style: style) { pages() }
    }

    static var style: OnboardingStyle {
        Typeface.register()
        var style = OnboardingStyle()
        style.titleFont = Typeface.font(.display, weight: .semibold, scale: 28 / 24)
        style.messageFont = Typeface.font(.emphasis)
        style.itemTitleFont = Typeface.font(.body, weight: .semibold)
        style.bodyFont = Typeface.font(.body)
        style.noteFont = Typeface.font(.label)
        style.keyFont = Typeface.font(.title, weight: .medium, scale: 18 / 20)
        style.primaryText = Palette.ink.color
        style.secondaryText = Palette.ink2.color
        style.accent = Palette.mark.color
        style.groupBackground = Palette.surface.color
        style.separator = Palette.rule.color
        style.cornerRadius = Radius.card
        style.background = AnyView(Palette.paper.color)
        style.primaryButton = OnboardingButtonStyle(SVButtonStyle(.primary))
        style.secondaryButton = OnboardingButtonStyle(SVButtonStyle(.secondary))
        return style
    }

    @OnboardingBuilder
    static func pages() -> [OnboardingPage] {
        OnboardingPage.welcome(
            title: "Welcome to Swapview",
            message: "Switch to the window, not the app. Hold Option and press Tab to see every open window, then let go on the one you want."
        ) {
            WelcomeSheet()
        }
        OnboardingPage.permission(.accessibility(
            reason: "Swapview needs Accessibility to list your windows and bring the one you pick to the front."
        ))
        OnboardingPage.permission(.screenRecording(
            reason: "Optional. It lets each frame show a picture of its window; without it you see the app icon and the window’s shape.",
            instructions: "macOS reminds you from time to time that Swapview can see your screen. It only looks while the switcher is open."
        ))
        OnboardingPage.done(
            title: "Hold ⌥ and press Tab",
            message: "Press Tab again or use the arrows or the pointer to move, and let go to switch. Esc cancels.",
            items: [
                OnboardingItem(symbol: "character.cursor.ibeam", title: "Type to filter", detail: "Letters filter by app or title. Q, W, M and H quit, close, minimize and hide."),
                OnboardingItem(symbol: "menubar.rectangle", title: "Settings are in the menu bar", detail: "Command-Tab, Spaces, displays and excluded apps."),
            ],
            finishTitle: "Start Using Swapview"
        )
    }
}

/// A small, real contact sheet for the welcome page: Swapview's own view with three generated windows.
private struct WelcomeSheet: View {
    @State private var model: SheetModel = {
        var metrics = SheetMetrics()
        metrics.maxFrameWidth = 132
        metrics.minFrameWidth = 100
        metrics.gap = 16
        metrics.horizontalPadding = 18
        metrics.headerHeight = 30
        metrics.footerHeight = 26
        metrics.verticalPadding = 8
        metrics.captionHeight = 36
        metrics.minPanelWidth = 300
        let entries = Array(Fixtures.entries(count: 3))
        let layout = SheetLayout.compute(count: entries.count, available: CGSize(width: 480, height: 240), metrics: metrics)
        let model = SheetModel(state: SwitcherState(entries: entries, mode: .held), layout: layout, metrics: metrics, showsPictures: true)
        model.pictures = Fixtures.pictures(for: entries, width: 300)
        return model
    }()

    var body: some View {
        ContactSheetView(model: model)
            .onAppear { model.icons = Fixtures.icons(for: model.state.entries) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("An example of the switcher: three windows, with the second one chosen.")
            .frame(maxWidth: .infinity)
    }
}
