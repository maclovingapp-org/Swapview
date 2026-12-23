import Foundation

/// An sRGB colour as 0–1 components, for contrast checks of the design tokens.
public struct RGB: Sendable, Equatable, CustomStringConvertible {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// `0xRRGGBB`.
    public init(hex: UInt32, alpha: Double = 1) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
        self.alpha = alpha
    }

    public var description: String {
        String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
            + (alpha < 1 ? String(format: " at %.0f%%", alpha * 100) : "")
    }

    /// This colour drawn over an opaque background.
    public func over(_ background: RGB) -> RGB {
        RGB(
            red: red * alpha + background.red * (1 - alpha),
            green: green * alpha + background.green * (1 - alpha),
            blue: blue * alpha + background.blue * (1 - alpha)
        )
    }

    /// WCAG 2 relative luminance.
    public var luminance: Double {
        func channel(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }
}

public enum Contrast {
    /// WCAG 2 contrast ratio of a foreground (composited over the background if translucent) and a background.
    public static func ratio(_ foreground: RGB, _ background: RGB) -> Double {
        let fg = foreground.alpha < 1 ? foreground.over(background) : foreground
        let l1 = fg.luminance, l2 = background.luminance
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    /// Body text needs 4.5:1 (WCAG AA).
    public static let text = 4.5
    /// Controls, focus rings and meaningful graphics need 3:1.
    public static let nonText = 3.0
}
