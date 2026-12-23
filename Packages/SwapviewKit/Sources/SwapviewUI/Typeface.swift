import AppKit
import CoreText
import SwiftUI

/// Instrument Sans (SIL Open Font License 1.1), bundled as one variable font (weight 400–700).
public enum Typeface {
    public static let family = "Instrument Sans"
    private static let state = RegistrationState()

    final class RegistrationState: @unchecked Sendable {
        let lock = NSLock()
        var registered = false
        var cache: [String: NSFont] = [:]
    }

    /// Registers the bundled font for this process. Safe to call more than once.
    @discardableResult
    public static func register() -> Bool {
        state.lock.lock()
        defer { state.lock.unlock() }
        if state.registered { return true }
        guard let url = Bundle.module.url(forResource: "InstrumentSans-Variable", withExtension: "ttf", subdirectory: "Fonts") else {
            return false
        }
        var error: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        // "Already registered" is fine.
        state.registered = ok || NSFont(name: "InstrumentSans-Regular", size: 12) != nil
        return state.registered
    }

    /// The licence text, for LICENSES.md and the app bundle.
    public static var licenseURL: URL? {
        Bundle.module.url(forResource: "InstrumentSans-OFL", withExtension: "txt", subdirectory: "Fonts")
    }

    /// The font at a size and weight (400 regular, 500 medium, 600 semibold, 700 bold).
    public static func nsFont(size: CGFloat, weight: CGFloat = 400, tabularNumbers: Bool = false) -> NSFont {
        let key = "\(size)-\(weight)-\(tabularNumbers)"
        state.lock.lock()
        if let cached = state.cache[key] { state.lock.unlock(); return cached }
        state.lock.unlock()
        register()
        let wght: UInt32 = 0x7767_6874 // 'wght'
        var attributes: [NSFontDescriptor.AttributeName: Any] = [
            .family: family,
            NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [NSNumber(value: wght): NSNumber(value: Double(weight))],
        ]
        if tabularNumbers {
            attributes[.featureSettings] = [[
                NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
                NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector,
            ]]
        }
        let descriptor = NSFontDescriptor(fontAttributes: attributes)
        let font = NSFont(descriptor: descriptor, size: size).flatMap { $0.familyName == family ? $0 : nil }
            ?? NSFont.systemFont(ofSize: size, weight: NSFont.Weight(rawValue: (weight - 400) / 500))
        state.lock.lock()
        state.cache[key] = font
        state.lock.unlock()
        return font
    }

    public static func font(_ style: TypeStyle, weight: Weight = .regular, scale: CGFloat = 1, tabular: Bool = false) -> Font {
        Font(nsFont(size: (style.size * scale).rounded(.toNearestOrEven), weight: weight.value, tabularNumbers: tabular))
    }

    public enum Weight: Sendable {
        case regular, medium, semibold, bold

        var value: CGFloat {
            switch self {
            case .regular: 400
            case .medium: 500
            case .semibold: 600
            case .bold: 700
            }
        }
    }
}

private struct SwapviewFontModifier: ViewModifier {
    @Environment(\.swapviewTextScale) private var scale
    let style: TypeStyle
    let weight: Typeface.Weight
    let tabular: Bool

    func body(content: Content) -> some View {
        content.font(Typeface.font(style, weight: weight, scale: scale, tabular: tabular))
    }
}

public extension View {
    /// Sets an Instrument Sans style, scaled by Settings › Text size.
    func svFont(_ style: TypeStyle, _ weight: Typeface.Weight = .regular, tabular: Bool = false) -> some View {
        modifier(SwapviewFontModifier(style: style, weight: weight, tabular: tabular))
    }
}
