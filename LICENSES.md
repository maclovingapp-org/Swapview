# Licences

Swapview: GPL-3.0 (see LICENSE). © 2026 Macloving, a Space Cherries LLC product.

| Component | Version | Licence | How it's used |
|---|---|---|---|
| Instrument Sans | variable font (Google Fonts build), weight 400–700, width 75–100 | SIL Open Font License 1.1 (`Packages/SwapviewKit/Sources/SwapviewUI/Resources/Fonts/InstrumentSans-OFL.txt`, shipped in the app bundle) | Bundled interface typeface, registered for the process only |
| Sparkle | 2.9.0 (through MaclovingKit, `from: 2.6.0`, as pinned by MaclovingKit's Package.resolved) | MIT | Updates, linked as a framework, thinned to arm64 |
| MaclovingKit | 1.0.0 | MIT, https://github.com/maclovingapp-org/macloving-kit | About window, onboarding, updates |

No other third-party code. Apple frameworks only: AppKit, SwiftUI, ApplicationServices (Accessibility),
CoreGraphics, Carbon (hot keys, keyboard layout), ScreenCaptureKit, ServiceManagement.
