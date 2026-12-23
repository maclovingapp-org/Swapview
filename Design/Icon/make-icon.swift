// Swapview's app icon, as vector artwork. One geometry, written out two ways:
//   swapview-icon.svg               the source artwork (light appearance)
//   ../../App/Resources/AppIcon.icon/Assets/{light,dark,tinted}.png   the layers Xcode compiles
//
// Run from the repository root:  swift Design/Icon/make-icon.swift
//
// A contact sheet: four frames on graphite, each a print with a caption strip. The chosen frame has a thick
// paper-white border, and a grease-pencil tick marks it, the way a photographer marks the keeper on a sheet.
import AppKit
import Foundation

struct RGBA { var r, g, b, a: CGFloat
    init(_ hex: UInt32, _ a: CGFloat = 1) { r = CGFloat((hex >> 16) & 255) / 255; g = CGFloat((hex >> 8) & 255) / 255; b = CGFloat(hex & 255) / 255; self.a = a }
    var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var svg: String { String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255)) }
    var gray: RGBA { let l = 0.2126 * r + 0.7152 * g + 0.0722 * b; var c = self; c.r = l; c.g = l; c.b = l; return c }
}

struct Palette {
    var sheet: RGBA, well: RGBA, prints: [RGBA], printBar: RGBA, caption1: RGBA, caption2: RGBA, paper: RGBA, mark: RGBA
    static let light = Palette(
        sheet: RGBA(0x2A2926), well: RGBA(0x1A1917),
        prints: [RGBA(0x8F8A80), RGBA(0xD9D4C9), RGBA(0x6E6A62), RGBA(0xB4AEA3)],
        printBar: RGBA(0x000000, 0.18), caption1: RGBA(0xA9A499), caption2: RGBA(0x6F6B63),
        paper: RGBA(0xF6F2EA), mark: RGBA(0xE0533F)
    )
    static let dark = Palette(
        sheet: RGBA(0x151513), well: RGBA(0x0B0B0A),
        prints: [RGBA(0x77736A), RGBA(0xC9C4B9), RGBA(0x5A5750), RGBA(0x9D988E)],
        printBar: RGBA(0x000000, 0.2), caption1: RGBA(0x8F8A80), caption2: RGBA(0x57544D),
        paper: RGBA(0xEEEAE2), mark: RGBA(0xEF6A55)
    )
    var tinted: Palette {
        Palette(sheet: RGBA(0x1C1C1C), well: RGBA(0x101010), prints: prints.map(\.gray), printBar: printBar,
                caption1: caption1.gray, caption2: caption2.gray, paper: RGBA(0xF2F2F2), mark: RGBA(0xFFFFFF))
    }
}

enum Shape {
    case rect(CGRect, radius: CGFloat, fill: RGBA)
    case strokeRect(CGRect, radius: CGFloat, width: CGFloat, color: RGBA)
    case polyline([CGPoint], width: CGFloat, color: RGBA)
}

/// The artwork on a 1024 × 1024 canvas, top-left origin. The system masks it to the icon shape.
func artwork(_ p: Palette) -> [Shape] {
    var shapes: [Shape] = [.rect(CGRect(x: 0, y: 0, width: 1024, height: 1024), radius: 0, fill: p.sheet)]
    let frameW: CGFloat = 318, pictureH: CGFloat = 212, captionH: CGFloat = 58, gap: CGFloat = 70
    let gridW = frameW * 2 + gap, gridH = (pictureH + captionH) * 2 + gap
    let x0 = (1024 - gridW) / 2, y0 = (1024 - gridH) / 2 + 6
    let chosen = 1
    for i in 0..<4 {
        let col = CGFloat(i % 2), row = CGFloat(i / 2)
        let x = x0 + col * (frameW + gap), y = y0 + row * (pictureH + captionH + gap)
        let well = CGRect(x: x, y: y, width: frameW, height: pictureH)
        shapes.append(.rect(well, radius: 10, fill: p.well))
        let print = well.insetBy(dx: 18, dy: 18)
        shapes.append(.rect(print, radius: 6, fill: p.prints[i]))
        shapes.append(.rect(CGRect(x: print.minX, y: print.minY, width: print.width, height: 22), radius: 0, fill: p.printBar))
        // Caption: title and app, as bars.
        shapes.append(.rect(CGRect(x: x + 2, y: y + pictureH + 18, width: frameW * (i == chosen ? 0.62 : 0.52), height: 14), radius: 7, fill: p.caption1))
        shapes.append(.rect(CGRect(x: x + 2, y: y + pictureH + 40, width: frameW * 0.3, height: 10), radius: 5, fill: p.caption2))
        if i == chosen {
            let border = CGRect(x: x, y: y, width: frameW, height: pictureH + captionH).insetBy(dx: -22, dy: -22)
            shapes.append(.strokeRect(border, radius: 22, width: 20, color: p.paper))
            // The grease-pencil tick, just outside the border's lower right.
            shapes.append(.polyline([
                CGPoint(x: border.maxX - 58, y: border.maxY - 8),
                CGPoint(x: border.maxX - 32, y: border.maxY + 18),
                CGPoint(x: border.maxX + 20, y: border.maxY - 40),
            ], width: 26, color: p.mark))
        }
    }
    return shapes
}

func render(_ shapes: [Shape], to url: URL) throws {
    let size = 1024
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: 1, y: -1)
    for shape in shapes {
        switch shape {
        case let .rect(r, radius, fill):
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.setFillColor(fill.cg); ctx.fillPath()
        case let .strokeRect(r, radius, width, color):
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.setStrokeColor(color.cg); ctx.setLineWidth(width); ctx.strokePath()
        case let .polyline(points, width, color):
            ctx.addLines(between: points)
            ctx.setStrokeColor(color.cg); ctx.setLineWidth(width); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.strokePath()
        }
    }
    let image = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

func svg(_ shapes: [Shape]) -> String {
    var out = [#"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">"#,
               "<!-- Swapview app icon (light). Generated by make-icon.swift; edit the Swift, not this file. -->"]
    func n(_ v: CGFloat) -> String { String(format: "%.1f", v) }
    for shape in shapes {
        switch shape {
        case let .rect(r, radius, fill):
            out.append(#"<rect x="\#(n(r.minX))" y="\#(n(r.minY))" width="\#(n(r.width))" height="\#(n(r.height))" rx="\#(n(radius))" fill="\#(fill.svg)"\#(fill.a < 1 ? " fill-opacity=\"\(n(fill.a))\"" : "")/>"#)
        case let .strokeRect(r, radius, width, color):
            out.append(#"<rect x="\#(n(r.minX))" y="\#(n(r.minY))" width="\#(n(r.width))" height="\#(n(r.height))" rx="\#(n(radius))" fill="none" stroke="\#(color.svg)" stroke-width="\#(n(width))"/>"#)
        case let .polyline(points, width, color):
            let list = points.map { "\(n($0.x)),\(n($0.y))" }.joined(separator: " ")
            out.append(#"<polyline points="\#(list)" fill="none" stroke="\#(color.svg)" stroke-width="\#(n(width))" stroke-linecap="round" stroke-linejoin="round"/>"#)
        }
    }
    out.append("</svg>")
    return out.joined(separator: "\n") + "\n"
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("App/Resources/AppIcon.icon/Assets")
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
try render(artwork(.light), to: assets.appendingPathComponent("light.png"))
try render(artwork(.dark), to: assets.appendingPathComponent("dark.png"))
try render(artwork(Palette.light.tinted), to: assets.appendingPathComponent("tinted.png"))
try svg(artwork(.light)).write(to: root.appendingPathComponent("Design/Icon/swapview-icon.svg"), atomically: true, encoding: .utf8)
let json = """
{
  "groups" : [
    {
      "layers" : [
        {
          "glass" : false,
          "image-name-specializations" : [
            { "value" : "light.png" },
            { "appearance" : "dark", "value" : "dark.png" },
            { "appearance" : "tinted", "value" : "tinted.png" }
          ],
          "name" : "Contact sheet"
        }
      ],
      "shadow" : { "kind" : "none", "opacity" : 0 },
      "specular" : false,
      "translucency" : { "enabled" : false, "value" : 0 }
    }
  ],
  "supported-platforms" : {
    "squares" : [ "macOS" ]
  }
}

"""
try json.write(to: root.appendingPathComponent("App/Resources/AppIcon.icon/icon.json"), atomically: true, encoding: .utf8)
print("Wrote the icon layers and the SVG.")
