import AppKit
import SwiftUI

/// Swapview's own icon set, drawn on a 16 pt grid with one 1.5 pt stroke, round ends and joins. The app's
/// windows never use SF Symbols; add a drawing here for any new glyph.
public enum Glyph: String, CaseIterable, Sendable {
    /// The app's mark: four frames on a sheet, the top-left one chosen. Also the menu bar icon.
    case sheet
    case close
    case minimize
    case hide
    case quit
    case search
    case plus
    case minus
    case check
    case alert
    case keyboard
    case display
    case spaces
    case picture
    case openExternal
    case chevronDown
    case sliders
    case ban
    case lock
    case restart

    /// The outline, in a 16 × 16 square.
    func path() -> Path {
        var p = Path()
        switch self {
        case .sheet:
            // Four frames; the chosen one (top left) has a heavier border drawn as a second, inset outline.
            p.addRoundedRect(in: CGRect(x: 1.75, y: 1.75, width: 5.5, height: 5.5), cornerSize: CGSize(width: 1, height: 1))
            p.addRoundedRect(in: CGRect(x: 2.85, y: 2.85, width: 3.3, height: 3.3), cornerSize: CGSize(width: 0.4, height: 0.4))
            p.addRoundedRect(in: CGRect(x: 8.75, y: 1.75, width: 5.5, height: 5.5), cornerSize: CGSize(width: 1, height: 1))
            p.addRoundedRect(in: CGRect(x: 1.75, y: 8.75, width: 5.5, height: 5.5), cornerSize: CGSize(width: 1, height: 1))
            p.addRoundedRect(in: CGRect(x: 8.75, y: 8.75, width: 5.5, height: 5.5), cornerSize: CGSize(width: 1, height: 1))
        case .close:
            p.move(to: CGPoint(x: 4, y: 4)); p.addLine(to: CGPoint(x: 12, y: 12))
            p.move(to: CGPoint(x: 12, y: 4)); p.addLine(to: CGPoint(x: 4, y: 12))
        case .minimize:
            p.move(to: CGPoint(x: 3.5, y: 8)); p.addLine(to: CGPoint(x: 12.5, y: 8))
        case .hide:
            // An eye, closed: the lower lid and three lashes.
            p.move(to: CGPoint(x: 2, y: 7))
            p.addQuadCurve(to: CGPoint(x: 14, y: 7), control: CGPoint(x: 8, y: 13))
            p.move(to: CGPoint(x: 8, y: 10)); p.addLine(to: CGPoint(x: 8, y: 12.5))
            p.move(to: CGPoint(x: 4.6, y: 9)); p.addLine(to: CGPoint(x: 3.4, y: 11))
            p.move(to: CGPoint(x: 11.4, y: 9)); p.addLine(to: CGPoint(x: 12.6, y: 11))
        case .quit:
            p.addArc(center: CGPoint(x: 8, y: 8.75), radius: 5, startAngle: .degrees(-55), endAngle: .degrees(235), clockwise: false)
            p.move(to: CGPoint(x: 8, y: 2)); p.addLine(to: CGPoint(x: 8, y: 8))
        case .search:
            p.addEllipse(in: CGRect(x: 2.5, y: 2.5, width: 8, height: 8))
            p.move(to: CGPoint(x: 9.25, y: 9.25)); p.addLine(to: CGPoint(x: 13.5, y: 13.5))
        case .plus:
            p.move(to: CGPoint(x: 8, y: 3)); p.addLine(to: CGPoint(x: 8, y: 13))
            p.move(to: CGPoint(x: 3, y: 8)); p.addLine(to: CGPoint(x: 13, y: 8))
        case .minus:
            p.move(to: CGPoint(x: 3, y: 8)); p.addLine(to: CGPoint(x: 13, y: 8))
        case .check:
            p.move(to: CGPoint(x: 3, y: 8.5)); p.addLine(to: CGPoint(x: 6.5, y: 12)); p.addLine(to: CGPoint(x: 13, y: 4.5))
        case .alert:
            p.move(to: CGPoint(x: 8, y: 2.25))
            p.addLine(to: CGPoint(x: 14.25, y: 13.5)); p.addLine(to: CGPoint(x: 1.75, y: 13.5)); p.closeSubpath()
            p.move(to: CGPoint(x: 8, y: 6.5)); p.addLine(to: CGPoint(x: 8, y: 9.5))
            p.move(to: CGPoint(x: 8, y: 11.6)); p.addLine(to: CGPoint(x: 8, y: 11.65))
        case .keyboard:
            p.addRoundedRect(in: CGRect(x: 1.75, y: 4, width: 12.5, height: 8.5), cornerSize: CGSize(width: 1.5, height: 1.5))
            for x in stride(from: 4.5, through: 11.5, by: 2.33) {
                p.move(to: CGPoint(x: x, y: 6.75)); p.addLine(to: CGPoint(x: x + 0.05, y: 6.75))
            }
            p.move(to: CGPoint(x: 5, y: 9.75)); p.addLine(to: CGPoint(x: 11, y: 9.75))
        case .display:
            p.addRoundedRect(in: CGRect(x: 1.75, y: 2.5, width: 12.5, height: 8.5), cornerSize: CGSize(width: 1.25, height: 1.25))
            p.move(to: CGPoint(x: 8, y: 11)); p.addLine(to: CGPoint(x: 8, y: 13.5))
            p.move(to: CGPoint(x: 5, y: 13.5)); p.addLine(to: CGPoint(x: 11, y: 13.5))
        case .spaces:
            p.addRoundedRect(in: CGRect(x: 4.5, y: 2, width: 9.5, height: 7), cornerSize: CGSize(width: 1.25, height: 1.25))
            p.move(to: CGPoint(x: 2, y: 6.5))
            p.addLine(to: CGPoint(x: 2, y: 12.75))
            p.addQuadCurve(to: CGPoint(x: 3.25, y: 14), control: CGPoint(x: 2, y: 14))
            p.addLine(to: CGPoint(x: 10.5, y: 14))
        case .picture:
            p.addRoundedRect(in: CGRect(x: 1.75, y: 2.75, width: 12.5, height: 10.5), cornerSize: CGSize(width: 1.25, height: 1.25))
            p.move(to: CGPoint(x: 1.75, y: 11))
            p.addLine(to: CGPoint(x: 6, y: 7.25)); p.addLine(to: CGPoint(x: 9, y: 10)); p.addLine(to: CGPoint(x: 10.75, y: 8.5))
            p.addLine(to: CGPoint(x: 14.25, y: 11.5))
            p.addEllipse(in: CGRect(x: 10, y: 4.75, width: 1.5, height: 1.5))
        case .openExternal:
            p.move(to: CGPoint(x: 7, y: 3)); p.addLine(to: CGPoint(x: 3.25, y: 3))
            p.addLine(to: CGPoint(x: 3.25, y: 12.75)); p.addLine(to: CGPoint(x: 13, y: 12.75)); p.addLine(to: CGPoint(x: 13, y: 9))
            p.move(to: CGPoint(x: 9.5, y: 2.75)); p.addLine(to: CGPoint(x: 13.25, y: 2.75)); p.addLine(to: CGPoint(x: 13.25, y: 6.5))
            p.move(to: CGPoint(x: 13, y: 3)); p.addLine(to: CGPoint(x: 7.75, y: 8.25))
        case .chevronDown:
            p.move(to: CGPoint(x: 4, y: 6.25)); p.addLine(to: CGPoint(x: 8, y: 10.25)); p.addLine(to: CGPoint(x: 12, y: 6.25))
        case .sliders:
            p.move(to: CGPoint(x: 2, y: 5)); p.addLine(to: CGPoint(x: 14, y: 5))
            p.move(to: CGPoint(x: 2, y: 11)); p.addLine(to: CGPoint(x: 14, y: 11))
            p.addEllipse(in: CGRect(x: 8.5, y: 3, width: 4, height: 4))
            p.addEllipse(in: CGRect(x: 3.5, y: 9, width: 4, height: 4))
        case .ban:
            p.addEllipse(in: CGRect(x: 2, y: 2, width: 12, height: 12))
            p.move(to: CGPoint(x: 3.9, y: 12.1)); p.addLine(to: CGPoint(x: 12.1, y: 3.9))
        case .lock:
            p.addRoundedRect(in: CGRect(x: 3, y: 7, width: 10, height: 7), cornerSize: CGSize(width: 1.5, height: 1.5))
            p.move(to: CGPoint(x: 5.25, y: 7))
            p.addLine(to: CGPoint(x: 5.25, y: 5))
            p.addArc(center: CGPoint(x: 8, y: 5), radius: 2.75, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: CGPoint(x: 10.75, y: 7))
        case .restart:
            p.addArc(center: CGPoint(x: 8, y: 8.5), radius: 5, startAngle: .degrees(-80), endAngle: .degrees(200), clockwise: false)
            p.move(to: CGPoint(x: 5.6, y: 1.9)); p.addLine(to: CGPoint(x: 8.9, y: 3.6)); p.addLine(to: CGPoint(x: 6.9, y: 6.6))
        }
        return p
    }

    /// An `NSImage` of the glyph. Template images take the menu bar's colour.
    public func image(size: CGFloat = 16, template: Bool = true, color: NSColor = .black) -> NSImage {
        let path = path()
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let scale = rect.width / 16
            context.scaleBy(x: scale, y: scale)
            context.addPath(path.cgPath)
            context.setStrokeColor(color.cgColor)
            context.setLineWidth(Stroke.glyph)
            context.setLineCap(.round)
            context.setLineJoin(.round)
            context.strokePath()
            return true
        }
        image.isTemplate = template
        image.accessibilityDescription = rawValue
        return image
    }
}

/// A glyph as a SwiftUI shape, scaled from the 16 pt grid.
public struct GlyphShape: Shape {
    public let glyph: Glyph

    public init(_ glyph: Glyph) { self.glyph = glyph }

    public func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 16
        return glyph.path().applying(
            CGAffineTransform(translationX: rect.midX - 8 * scale, y: rect.midY - 8 * scale).scaledBy(x: scale, y: scale)
        )
    }
}

/// A glyph drawn at `size` points with the standard stroke (thicker in proportion when larger).
public struct GlyphView: View {
    let glyph: Glyph
    let size: CGFloat

    public init(_ glyph: Glyph, size: CGFloat = 16) {
        self.glyph = glyph
        self.size = size
    }

    public var body: some View {
        GlyphShape(glyph)
            .stroke(style: StrokeStyle(lineWidth: Stroke.glyph * max(1, size / 16), lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
