// Draws the app icon and writes every size into the asset catalog. Run after changing it: swift tools/make-icon.swift
import AppKit
import SwiftUI

typealias P = CGPoint
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}

/// Drawn on Apple's 1024 grid, y down: an 824 square with rounded corners, centred.
func draw(in c: CGContext, pixels: Int) {
    let small = pixels <= 32
    func shape(_ points: [P], _ color: Int, _ a: CGFloat = 1) {
        c.beginPath(); c.addLines(between: points); c.closePath(); c.setFillColor(rgb(color, a)); c.fillPath()
    }
    func gradient(_ stops: [(Int, CGFloat, CGFloat)]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: stops.map { rgb($0.0, $0.1) } as CFArray, locations: stops.map(\.2))!
    }
    /// A flame `w` wide and `h` high standing on `base`, its tip leaning right.
    func flame(_ base: P, _ w: CGFloat, _ h: CGFloat, _ color: Int) {
        func q(_ x: CGFloat, _ y: CGFloat) -> P { P(x: base.x + x * w, y: base.y - y * h) }
        c.beginPath(); c.move(to: q(0, 0))
        c.addCurve(to: q(-0.47, 0.40), control1: q(-0.32, 0), control2: q(-0.50, 0.17))
        c.addCurve(to: q(-0.40, 0.68), control1: q(-0.45, 0.52), control2: q(-0.46, 0.60))
        c.addCurve(to: q(-0.20, 0.53), control1: q(-0.36, 0.60), control2: q(-0.28, 0.54))
        c.addCurve(to: q(0.12, 1.0), control1: q(-0.17, 0.72), control2: q(-0.02, 0.86))
        c.addCurve(to: q(0.27, 0.58), control1: q(0.10, 0.84), control2: q(0.17, 0.71))
        c.addCurve(to: q(0.36, 0.72), control1: q(0.31, 0.62), control2: q(0.34, 0.66))
        c.addCurve(to: q(0.47, 0.36), control1: q(0.44, 0.61), control2: q(0.49, 0.49))
        c.addCurve(to: q(0, 0), control1: q(0.46, 0.14), control2: q(0.30, 0))
        c.closePath(); c.setFillColor(rgb(color)); c.fillPath()
    }
    func log(_ a: P, _ b: P, _ width: CGFloat) {
        c.setLineCap(.round)
        for (w, color) in [(width, 0x2A1B33), (width * 0.62, 0x5B3140)] {
            c.setStrokeColor(rgb(color)); c.setLineWidth(w); c.move(to: a); c.addLine(to: b); c.strokePath()
        }
    }

    c.addPath(RoundedRectangle(cornerRadius: 185.4, style: .continuous).path(in: CGRect(x: 100, y: 100, width: 824, height: 824)).cgPath)
    c.clip()

    // dusk
    c.drawLinearGradient(gradient([(0x1F2F86, 1, 0), (0x4C5FC4, 1, 0.55), (0xC7A9DD, 1, 1)]), start: P(x: 512, y: 100), end: P(x: 512, y: 700), options: [])
    if !small {
        for (x, y, r) in [(210, 215, 7), (330, 170, 5), (705, 190, 6), (820, 290, 8), (255, 350, 5), (770, 400, 5), (400, 265, 4), (640, 145, 4)] as [(CGFloat, CGFloat, CGFloat)] {
            c.setFillColor(rgb(0xEEF1FF, 0.85)); c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
    }

    // side peaks, then the main one: a warm face, a shaded face and bare rock
    shape([P(x: 60, y: 760), P(x: 232, y: 452), P(x: 420, y: 760)], 0x8F9BE0)
    shape([P(x: 232, y: 452), P(x: 300, y: 560), P(x: 262, y: 640), P(x: 330, y: 760), P(x: 420, y: 760)], 0x6474C8)
    shape([P(x: 610, y: 760), P(x: 806, y: 430), P(x: 980, y: 760)], 0x8F9BE0)
    shape([P(x: 806, y: 430), P(x: 850, y: 560), P(x: 815, y: 650), P(x: 880, y: 760), P(x: 980, y: 760)], 0x6474C8)
    shape([P(x: 170, y: 780), P(x: 512, y: 190), P(x: 854, y: 780)], 0xF6E3EA)
    shape([P(x: 512, y: 190), P(x: 548, y: 330), P(x: 505, y: 430), P(x: 580, y: 560), P(x: 540, y: 780), P(x: 854, y: 780)], 0x7485D6)
    if !small {
        shape([P(x: 430, y: 332), P(x: 462, y: 395), P(x: 425, y: 470), P(x: 385, y: 410)], 0x8C86B8)
        shape([P(x: 330, y: 504), P(x: 385, y: 540), P(x: 350, y: 640), P(x: 275, y: 599)], 0x8C86B8)
        shape([P(x: 600, y: 342), P(x: 655, y: 437), P(x: 640, y: 520), P(x: 592, y: 440)], 0x4C5AAE)
        shape([P(x: 700, y: 514), P(x: 765, y: 626), P(x: 735, y: 690), P(x: 672, y: 600)], 0x4C5AAE)
    }

    // snow, lit in rings by the fire
    c.beginPath(); c.move(to: P(x: 0, y: 740))
    c.addCurve(to: P(x: 1024, y: 735), control1: P(x: 300, y: 675), control2: P(x: 700, y: 690))
    c.addLine(to: P(x: 1024, y: 1024)); c.addLine(to: P(x: 0, y: 1024)); c.closePath()
    c.saveGState(); c.clip()
    c.setFillColor(rgb(0x7F8CDD)); c.fill(CGRect(x: 0, y: 600, width: 1024, height: 424))
    for (w, h, color) in [(860, 330, 0xCFA6CF), (640, 235, 0xF3B9A6), (470, 160, 0xFFDC9A)] as [(CGFloat, CGFloat, Int)] {
        c.setFillColor(rgb(color)); c.fillEllipse(in: CGRect(x: 512 - w / 2, y: 832 - h / 2, width: w, height: h))
    }
    c.restoreGState()

    // the fire: glow, three flat tones, logs
    c.drawRadialGradient(gradient([(0xFF9A3C, 0.60, 0), (0xFF7A3C, 0.22, 0.5), (0xFF7A3C, 0, 1)]), startCenter: P(x: 512, y: 640), startRadius: 0,
                         endCenter: P(x: 512, y: 640), endRadius: 380, options: [])
    flame(P(x: 512, y: 850), small ? 440 : 400, small ? 540 : 500, 0xF0452A)
    flame(P(x: 512, y: 850), small ? 340 : 312, small ? 415 : 385, 0xFF8A24)
    flame(P(x: 510, y: 850), small ? 225 : 214, small ? 275 : 262, 0xFFD23F)
    if !small { flame(P(x: 508, y: 850), 112, 142, 0xFFF6D2) }
    log(P(x: 376, y: 868), P(x: 610, y: 806), small ? 62 : 50)
    log(P(x: 648, y: 868), P(x: 414, y: 806), small ? 62 : 50)
    if !small {
        for (x, y, r) in [(655, 455, 9), (690, 540, 6), (372, 470, 8), (610, 330, 6), (425, 370, 5)] as [(CGFloat, CGFloat, CGFloat)] {
            c.setFillColor(rgb(0xFFC259)); c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
    }
}

let folder = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "EmberPeak/Assets.xcassets")
let set = folder.appendingPathComponent("AppIcon.appiconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
let info = ["author": "xcode", "version": 1] as [String: Any]
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = points * scale, name = "icon-\(points)\(scale == 2 ? "@2x" : "").png"
        let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: CGFloat(n)); c.scaleBy(x: CGFloat(n) / 1024, y: -CGFloat(n) / 1024)
        draw(in: c, pixels: n)
        try NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
func write(_ object: [String: Any], _ url: URL) throws {
    try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]).write(to: url)
}
try write(["info": info], folder.appendingPathComponent("Contents.json"))
try write(["info": info, "images": images], set.appendingPathComponent("Contents.json"))
print("Wrote \(images.count) sizes to \(set.path)")
