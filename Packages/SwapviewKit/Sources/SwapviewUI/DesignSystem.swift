import AppKit
import SwapviewCore
import SwiftUI

// Swapview's design tokens: every colour by role, the type scale, spacing, radii and motion. Views use these
// and never literals. docs/design-system.md explains them; Tests/SwapviewUITests measure the contrast table.
//
// The look is a photographer's contact sheet: the switcher is a graphite sheet with windows as evenly spaced
// frames, each with a narrow caption strip; the chosen frame gets a thick paper-white border. Settings is the
// same sheet in daylight: warm paper, graphite ink, and one grease-pencil red for marks and focus.

/// A colour role with its light, dark and Increase Contrast values.
public struct ColorToken: Sendable, Identifiable {
    public let id: String
    public let light: RGB
    public let dark: RGB
    public let lightHighContrast: RGB
    public let darkHighContrast: RGB

    init(_ id: String, light: RGB, dark: RGB, lightHC: RGB? = nil, darkHC: RGB? = nil) {
        self.id = id
        self.light = light
        self.dark = dark
        lightHighContrast = lightHC ?? light
        darkHighContrast = darkHC ?? dark
    }

    public func value(dark isDark: Bool, highContrast: Bool) -> RGB {
        switch (isDark, highContrast) {
        case (false, false): light
        case (true, false): dark
        case (false, true): lightHighContrast
        case (true, true): darkHighContrast
        }
    }

    public var nsColor: NSColor {
        let token = self
        return NSColor(name: NSColor.Name("swapview.\(id)")) { appearance in
            let match = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
            ])
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let highContrast = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            let rgb = token.value(dark: isDark, highContrast: highContrast)
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: rgb.alpha)
        }
    }

    public var color: Color { Color(nsColor: nsColor) }
}

/// Colours by role. "Sheet" roles are the switcher panel (always graphite: it's a contact sheet, a little
/// lighter when the Mac is in Light Mode); "paper" roles are Settings and onboarding, which follow Light and Dark.
public enum Palette {
    // MARK: The switcher sheet

    /// The panel itself.
    public static let sheet = ColorToken("sheet", light: RGB(hex: 0x2A2926), dark: RGB(hex: 0x171715))
    /// The panel's 1 px edge, so it separates from a dark desktop.
    public static let sheetEdge = ColorToken(
        "sheetEdge", light: RGB(hex: 0xFFFFFF, alpha: 0.10), dark: RGB(hex: 0xFFFFFF, alpha: 0.10),
        lightHC: RGB(hex: 0xFFFFFF, alpha: 0.35), darkHC: RGB(hex: 0xFFFFFF, alpha: 0.35)
    )
    /// Behind each picture: the darker well of an unexposed frame.
    public static let well = ColorToken("well", light: RGB(hex: 0x1A1917), dark: RGB(hex: 0x0D0D0C))
    /// The well's hairline.
    public static let wellEdge = ColorToken(
        "wellEdge", light: RGB(hex: 0xFFFFFF, alpha: 0.12), dark: RGB(hex: 0xFFFFFF, alpha: 0.11),
        lightHC: RGB(hex: 0xFFFFFF, alpha: 0.32), darkHC: RGB(hex: 0xFFFFFF, alpha: 0.32)
    )
    /// Window titles and anything read first on the sheet.
    public static let sheetInk = ColorToken("sheetInk", light: RGB(hex: 0xF1EDE5), dark: RGB(hex: 0xEEEAE2))
    /// App names, counts.
    public static let sheetInk2 = ColorToken(
        "sheetInk2", light: RGB(hex: 0xBCB7AD), dark: RGB(hex: 0xADA89E),
        lightHC: RGB(hex: 0xDAD5CB), darkHC: RGB(hex: 0xD3CEC4)
    )
    /// Frame numbers and key hints: quiet, still AA.
    public static let sheetInk3 = ColorToken(
        "sheetInk3", light: RGB(hex: 0xB0AB9F), dark: RGB(hex: 0x9C978C),
        lightHC: RGB(hex: 0xCCC7BD), darkHC: RGB(hex: 0xC4BFB5)
    )
    /// The chosen frame: a thick paper-white border. Never a glow.
    public static let selection = ColorToken("selection", light: RGB(hex: 0xF6F2EA), dark: RGB(hex: 0xF4F0E8))
    /// The frame under the pointer: a thin border, quieter than the selection.
    public static let hover = ColorToken(
        "hover", light: RGB(hex: 0xF4F0E8, alpha: 0.42), dark: RGB(hex: 0xF4F0E8, alpha: 0.36),
        lightHC: RGB(hex: 0xF4F0E8, alpha: 0.7), darkHC: RGB(hex: 0xF4F0E8, alpha: 0.7)
    )
    /// Small tags ("Minimized") and key caps on the sheet.
    public static let sheetChip = ColorToken(
        "sheetChip", light: RGB(hex: 0xFFFFFF, alpha: 0.09), dark: RGB(hex: 0xFFFFFF, alpha: 0.08),
        lightHC: RGB(hex: 0xFFFFFF, alpha: 0.16), darkHC: RGB(hex: 0xFFFFFF, alpha: 0.16)
    )
    public static let sheetChipEdge = ColorToken(
        "sheetChipEdge", light: RGB(hex: 0xFFFFFF, alpha: 0.16), dark: RGB(hex: 0xFFFFFF, alpha: 0.15),
        lightHC: RGB(hex: 0xFFFFFF, alpha: 0.4), darkHC: RGB(hex: 0xFFFFFF, alpha: 0.4)
    )
    /// The grease-pencil mark on the sheet: the filter caret and the filter label.
    public static let sheetMark = ColorToken("sheetMark", light: RGB(hex: 0xFF7A66), dark: RGB(hex: 0xF5715D))

    // MARK: Paper (Settings, onboarding)

    /// The window.
    public static let paper = ColorToken("paper", light: RGB(hex: 0xF3F1EC), dark: RGB(hex: 0x1B1A18))
    /// Groups of rows.
    public static let surface = ColorToken("surface", light: RGB(hex: 0xFBFAF7), dark: RGB(hex: 0x252422))
    /// The left rail of Settings.
    public static let rail = ColorToken("rail", light: RGB(hex: 0xEAE7E0), dark: RGB(hex: 0x141412))
    /// Hairlines between rows and around groups.
    public static let rule = ColorToken(
        "rule", light: RGB(hex: 0x1C1B19, alpha: 0.10), dark: RGB(hex: 0xFFFFFF, alpha: 0.09),
        lightHC: RGB(hex: 0x1C1B19, alpha: 0.35), darkHC: RGB(hex: 0xFFFFFF, alpha: 0.35)
    )
    public static let ink = ColorToken("ink", light: RGB(hex: 0x1C1B19), dark: RGB(hex: 0xEFEBE3))
    public static let ink2 = ColorToken(
        "ink2", light: RGB(hex: 0x58544C), dark: RGB(hex: 0xB0ABA1),
        lightHC: RGB(hex: 0x3A3732), darkHC: RGB(hex: 0xD4CFC5)
    )
    public static let ink3 = ColorToken(
        "ink3", light: RGB(hex: 0x6A655B), dark: RGB(hex: 0x9C978D),
        lightHC: RGB(hex: 0x45413B), darkHC: RGB(hex: 0xC9C4BA)
    )
    /// Filled controls: switches when on, the primary button, the selected segment.
    public static let control = ColorToken("control", light: RGB(hex: 0x24231F), dark: RGB(hex: 0xEDE9E1))
    public static let onControl = ColorToken("onControl", light: RGB(hex: 0xF7F5F0), dark: RGB(hex: 0x1B1A18))
    /// Outlines of controls that are off, and of secondary buttons.
    public static let controlEdge = ColorToken(
        "controlEdge", light: RGB(hex: 0x86817A), dark: RGB(hex: 0x7F7A72),
        lightHC: RGB(hex: 0x4F4B45), darkHC: RGB(hex: 0xB5B0A6)
    )
    /// The grease-pencil red: the current Settings section, focus rings, links.
    public static let mark = ColorToken(
        "mark", light: RGB(hex: 0xB93D2C), dark: RGB(hex: 0xF27F69),
        lightHC: RGB(hex: 0x962E20), darkHC: RGB(hex: 0xFF9C88)
    )
    /// Text fields.
    public static let field = ColorToken("field", light: RGB(hex: 0xFFFFFF), dark: RGB(hex: 0x1E1D1B))
    /// Allowed: always next to the word.
    public static let positive = ColorToken("positive", light: RGB(hex: 0x2D7541), dark: RGB(hex: 0x74C98D))
    /// Not allowed yet, or needs attention: always next to the word.
    public static let caution = ColorToken("caution", light: RGB(hex: 0x9A5300), dark: RGB(hex: 0xF2A65A))

    public static let all: [ColorToken] = [
        sheet, sheetEdge, well, wellEdge, sheetInk, sheetInk2, sheetInk3, selection, hover, sheetChip, sheetChipEdge,
        sheetMark, paper, surface, rail, rule, ink, ink2, ink3, control, onControl, controlEdge, mark, field,
        positive, caution,
    ]
}

/// One measured pair in the contrast table (docs/design-system.md).
public struct ContrastRequirement: Sendable {
    public enum Kind: String, Sendable { case text, nonText }
    public let foreground: ColorToken
    public let background: ColorToken
    /// Another layer under a translucent background (a chip on the sheet).
    public let base: ColorToken?
    public let kind: Kind
    public let use: String

    public var minimum: Double { kind == .text ? Contrast.text : Contrast.nonText }

    public func ratio(dark: Bool, highContrast: Bool) -> Double {
        var background = background.value(dark: dark, highContrast: highContrast)
        if let base {
            background = background.over(base.value(dark: dark, highContrast: highContrast))
        }
        return Contrast.ratio(foreground.value(dark: dark, highContrast: highContrast), background)
    }
}

public extension Palette {
    /// Every foreground/background pair the interface uses, and what it has to reach.
    static let contrastTable: [ContrastRequirement] = {
        typealias R = ContrastRequirement
        var pairs: [R] = []
        for background in [sheet, well] {
            pairs.append(R(foreground: sheetInk, background: background, base: nil, kind: .text, use: "Titles"))
            pairs.append(R(foreground: sheetInk2, background: background, base: nil, kind: .text, use: "App names"))
            pairs.append(R(foreground: sheetInk3, background: background, base: nil, kind: .text, use: "Frame numbers, hints"))
            pairs.append(R(foreground: selection, background: background, base: nil, kind: .nonText, use: "Selection frame"))
            pairs.append(R(foreground: sheetMark, background: background, base: nil, kind: .nonText, use: "Filter caret"))
        }
        pairs.append(R(foreground: sheetMark, background: sheet, base: nil, kind: .text, use: "Filter label"))
        pairs.append(R(foreground: sheet, background: selection, base: nil, kind: .text, use: "Sheet button label"))
        pairs.append(R(foreground: sheetInk, background: sheetChip, base: sheet, kind: .text, use: "Key caps"))
        pairs.append(R(foreground: sheetInk2, background: sheetChip, base: sheet, kind: .text, use: "Tags"))
        pairs.append(R(foreground: sheetInk3, background: sheetChip, base: sheet, kind: .text, use: "Tags (quiet)"))
        for background in [paper, surface, rail] {
            pairs.append(R(foreground: ink, background: background, base: nil, kind: .text, use: "Text"))
            pairs.append(R(foreground: ink2, background: background, base: nil, kind: .text, use: "Secondary text"))
            pairs.append(R(foreground: ink3, background: background, base: nil, kind: .text, use: "Notes, numbers"))
            pairs.append(R(foreground: mark, background: background, base: nil, kind: .text, use: "Current section, links"))
            pairs.append(R(foreground: mark, background: background, base: nil, kind: .nonText, use: "Focus ring"))
            pairs.append(R(foreground: control, background: background, base: nil, kind: .nonText, use: "Switch on, primary button"))
            pairs.append(R(foreground: controlEdge, background: background, base: nil, kind: .nonText, use: "Switch off, outlines"))
            pairs.append(R(foreground: positive, background: background, base: nil, kind: .text, use: "Allowed"))
            pairs.append(R(foreground: caution, background: background, base: nil, kind: .text, use: "Not allowed"))
        }
        pairs.append(R(foreground: onControl, background: control, base: nil, kind: .text, use: "Primary button label"))
        pairs.append(R(foreground: ink, background: field, base: nil, kind: .text, use: "Field text"))
        pairs.append(R(foreground: controlEdge, background: field, base: nil, kind: .nonText, use: "Field outline"))
        return pairs
    }()
}

// MARK: - Type

/// The type scale, in points at the standard text size. Instrument Sans (SIL OFL) throughout.
public enum TypeStyle: Sendable, CaseIterable {
    /// Frame numbers, tags.
    case micro
    /// App names in captions, key hints, notes.
    case caption
    /// Window titles in captions, row details.
    case label
    /// Settings rows, body text.
    case body
    /// Group titles, the filter text.
    case emphasis
    /// Settings page titles.
    case title
    /// Empty and permission states.
    case display

    public var size: CGFloat {
        switch self {
        case .micro: 10
        case .caption: 11
        case .label: 12
        case .body: 13
        case .emphasis: 15
        case .title: 20
        case .display: 24
        }
    }
}

public enum Spacing {
    public static let hairline: CGFloat = 1
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

public enum Radius {
    /// Pictures: nearly square, like a print.
    public static let frame: CGFloat = 3
    /// The selection border, which sits 4 pt outside the picture.
    public static let selection: CGFloat = 6
    public static let chip: CGFloat = 4
    public static let control: CGFloat = 6
    public static let card: CGFloat = 10
    public static let panel: CGFloat = 12
}

public enum Stroke {
    public static let hairline: CGFloat = 1
    public static let selection: CGFloat = 3
    /// How far the selection border sits outside the frame.
    public static let selectionOffset: CGFloat = 4
    public static let focus: CGFloat = 2
    /// Glyph line weight on the 16 pt grid.
    public static let glyph: CGFloat = 1.5
}

public enum Motion {
    /// The panel fades in; it never scales or slides.
    public static let panelFade: Double = 0.08
    /// A picture replaces the icon as it arrives ("develops").
    public static let develop: Double = 0.16
    /// Settings: section changes and switches.
    public static let control: Double = 0.14

    /// nil when Reduce Motion is on.
    public static func animation(_ duration: Double, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: duration)
    }
}

// MARK: - Environment

private struct TextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

public extension EnvironmentValues {
    /// Settings › Text size, applied to every Swapview font.
    var swapviewTextScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}
