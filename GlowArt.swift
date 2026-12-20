import SwiftUI
import UIKit

// Pre-rendered cats: Glow Fluff and Wild Cubs (shared by the app and the widget).
//
// Their soft, painted fur can't be drawn live with Canvas, so it is rendered ahead of time
// in layers: <prefix>_<id>_tail, <prefix>_<id>_body (paws, nose, whiskers, and fur where the eyes and mouth are)
// and the face parts: _eyes, _mouth, _purr (closed eyes), _meow (open mouth), _shush_eyes and _shush_mouth.
// Glow Fluff also has a soft halo, glow_<id>_glow.
//   Glow Fluff: tools/glow/render.html → glow_<id>_…   Wild Cubs: Figma AI art cut into layers → cubs_<id>_…
// Each layer covers the design area x −60…260, y −30…290 (room for the blur, so no edge shows); the cat sits on the floor at
// y ≈ 242, centred on x = 100. Here we place, squish, blink and sway those layers.

struct GlowLook {
    /// image name part: "peach" → glow_peach_body …
    let asset: String
    /// a dark line colour that suits the cat
    let lid: Color
    /// twinkles around the cat: design x, y, size, colour
    var stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = []
    /// picker chip
    let chip: [Color]
    /// image name prefix: "glow" → glow_peach_body, "cubs" → cubs_tiger_body
    var prefix = "glow"
    /// draws the <prefix>_<id>_glow halo layer (Glow Fluff only)
    var halo = true
    /// where the tail leaves the body (it sways around this point), design units
    var tailBase = CGPoint(x: 160, y: 224)
    /// how far the tail sways (1 = Glow Fluff)
    var tailSwing: CGFloat = 1
    /// eye centres, design units (left eye first)
    var eyes: [CGPoint] = [CGPoint(x: 70, y: 98), CGPoint(x: 130, y: 98)]
    /// half the eye height: the lid travels from eye top to bottom when blinking
    var eyeHalf: CGFloat = 19
    /// touch spots, design units
    var paws: [CGPoint] = [CGPoint(x: 80, y: 237), CGPoint(x: 120, y: 237)]
    var tail: [CGPoint] = [(168, 222), (186, 224), (198, 236), (194, 247), (174, 253), (150, 254), (132, 252)].map { CGPoint(x: $0.0, y: $0.1) }
    var ears: [CGPoint] = [CGPoint(x: 46, y: 34), CGPoint(x: 154, y: 34)]
    /// Glow Fluff: colours of the sparkles that fly out from under the finger while petting (none = no sparkles)
    var petSparkles: [UInt32] = []

    /// average eye height (the head zones are worked out from it)
    var eyeY: CGFloat { eyes.map(\.y).reduce(0, +) / CGFloat(max(1, eyes.count)) }
}

extension Breed {
    static let glowFluff: [Breed] = [
        // eyes, eye half-height and tail hinge were measured on the redrawn layers (design units)
        glow("Peach Puff", "peach", base: 0xFFB27D, light: 0xFFD9B8, shade: 0xF08A5A, line: 0xB8582E, nose: 0xF06A7A, lid: 0xB8582E,
             eyes: [(65.0, 110.2), (135.2, 111.6)], half: 18.8, hinge: (155.9, 230.5),
             sparkles: [0xFF9A5C, 0xFFB27D, 0xF06A7A, 0xFFD36B],
             tail: [(195, 140), (194, 150), (187, 160), (188, 170), (188, 180), (182, 190), (182, 200), (180, 210), (178, 220), (173, 230)]),
        glow("Coral Ember", "coral", base: 0xFF5E3A, light: 0xFF9A6B, shade: 0xE2401F, line: 0x8F2410, nose: 0xFFB7A8, lid: 0x8F2410,
             eyes: [(66.9, 111.6), (133.4, 109.7)], half: 18.3, hinge: (161.6, 231.2),
             sparkles: [0xFF5E3A, 0xFF9A6B, 0xFFC94D, 0xFF7EA0],
             tail: [(179, 130), (192, 140), (188, 150), (186, 160), (185, 170), (186, 180), (184, 190), (182, 200), (180, 210), (178, 220), (172, 230)]),
        glow("Bubblegum", "bubblegum", base: 0xF79AD7, light: 0xFFD3F0, shade: 0xD872C4, line: 0x9A3F86, nose: 0xE2557E, lid: 0x9A3F86,
             eyes: [(65.9, 113.5), (134.1, 113.5)], half: 18.8, hinge: (160.6, 231.7),
             sparkles: [0xF79AD7, 0xFF6FC0, 0xD872C4, 0xB98CFF],
             tail: [(192, 130), (198, 140), (195, 150), (192, 160), (189, 170), (186, 180), (186, 190), (184, 200), (182, 210), (180, 220), (174, 230)]),
        glow("Mint Sherbet", "mint", base: 0xA8F0C6, light: 0xE6FFF1, shade: 0x7FD9B5, line: 0x3F8F72, nose: 0xF27A8E, lid: 0x3F8F72,
             eyes: [(65.9, 106.6), (134.1, 107.6)], half: 18.8, hinge: (159.7, 229.3),
             sparkles: [0x7FD9B5, 0x5FE0C8, 0xA8F0C6, 0x9ED0F5],
             tail: [(194, 140), (188, 150), (186, 160), (186, 170), (184, 180), (184, 190), (184, 200), (182, 210), (180, 220), (175, 230)]),
        glow("Vanilla Cloud", "vanilla", base: 0xFFEADB, light: 0xFFFFFF, shade: 0xD9AE9C, line: 0xA8857A, nose: 0xF58AA0, lid: 0xA8857A,
             eyes: [(66.2, 115.1), (133.8, 114.4)], half: 18.1, hinge: (153.3, 222.0),
             sparkles: [0xF5C77E, 0xF58AA0, 0xD9AE9C, 0xFFD6A8],
             tail: [(180, 130), (183, 140), (186, 150), (180, 160), (182, 170), (182, 180), (178, 190), (176, 200), (174, 210), (172, 220), (167, 230)]),
        glow("Stardust", "stardust", base: 0x4A1C82, light: 0x8B5CD6, shade: 0x1E0A3C, line: 0x5B2AA0, nose: 0xFF8FB8, lid: 0xFF8FB8,
             eyes: [(65.9, 115.1), (134.1, 115.1)], half: 20.2, hinge: (159.9, 237.3),
             sparkles: [0xFFE8A8, 0xB98CFF, 0xFF8FB8, 0x8EC8F2],
             tail: [(198, 140), (197, 150), (194, 160), (192, 170), (188, 180), (188, 190), (188, 200), (186, 210), (182, 220), (176, 230)],
             stars: [(22, 40, 7, 0xFFF6D8), (178, 52, 5, 0xFFFFFF), (190, 150, 6, 0xFFE8A8), (10, 140, 4, 0xFFFFFF)])
    ]

    private static func glow(_ name: String, _ id: String, base: UInt32, light: UInt32, shade: UInt32, line: UInt32,
                             nose: UInt32, lid: UInt32, eyes: [(CGFloat, CGFloat)], half: CGFloat, hinge: (CGFloat, CGFloat),
                             sparkles: [UInt32], tail: [(CGFloat, CGFloat)], stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = []) -> Breed {
        var b = Breed(name: name, base: Color(hex: base), light: Color(hex: light), shade: Color(hex: shade),
                      mark: Color(hex: shade), line: Color(hex: line), detail: Color(hex: line),
                      eye: Color(hex: 0xFFB36B), nose: Color(hex: nose), pattern: .solid, id: id)
        b.glow = GlowLook(asset: id, lid: Color(hex: lid), stars: stars, chip: [Color(hex: light), Color(hex: base), Color(hex: shade)],
                          tailBase: CGPoint(x: hinge.0, y: hinge.1),
                          // a gentle sway: the painted tail shows a seam at the body if it swings far
                          tailSwing: 0.5,
                          eyes: eyes.map { CGPoint(x: $0.0, y: $0.1) }, eyeHalf: half,
                          tail: tail.map { CGPoint(x: $0.0, y: $0.1) },
                          petSparkles: sparkles)
        return b
    }

    // Wild Cubs: anime big-cat babies (Figma AI art, cut into layers). Eye, tail and ear spots
    // were measured on the layers (design units).
    static let wildCubs: [Breed] = [
        cub("Tora", "tiger", base: 0xF4A04A, light: 0xFFEBD2, shade: 0xB8621F, line: 0x6E3A14, nose: 0xF28B8B, lid: 0x5A2A12,
            eyes: [(64.5, 113.5), (135.5, 112.1)], half: 20, hinge: (169.8, 232.3),
            tail: [(173, 170), (176, 180), (180, 190), (182, 200), (182, 210), (178, 222)],
            ears: [(54, 38), (146, 36)]),
        cub("Sunny", "lion", base: 0xF2B65A, light: 0xFFF0D6, shade: 0xC9822E, line: 0x7A4A18, nose: 0xF29A8B, lid: 0x6A3A14,
            eyes: [(67.4, 119.8), (132.6, 121.2)], half: 17, hinge: (168.4, 227.4),
            tail: [(178, 170), (178, 180), (178, 190), (176, 200), (171, 212)],
            ears: [(50, 42), (150, 42)]),
        cub("Dotty", "leopard", base: 0xF0CF8A, light: 0xFFF4DE, shade: 0x8A5A2A, line: 0x6A4420, nose: 0xF29A9A, lid: 0x5A3A1A,
            eyes: [(64.3, 114.4), (135.7, 113.4)], half: 20, hinge: (169.4, 229.3),
            tail: [(176, 170), (178, 180), (183, 190), (184, 200), (188, 210), (190, 220), (180, 230)],
            ears: [(54, 38), (147, 36)]),
        cub("Mocha", "puma", base: 0xD9A877, light: 0xFBEBD8, shade: 0x8E5E36, line: 0x5A3620, nose: 0xE8908C, lid: 0x5A3620,
            eyes: [(68.2, 108.5), (131.8, 106.6)], half: 19, hinge: (171.3, 231.1),
            tail: [(184, 170), (186, 180), (186, 190), (186, 200), (186, 210), (180, 222)],
            ears: [(56, 40), (147, 36)]),
        cub("Shadow", "panther", base: 0x2E2838, light: 0x4A4258, shade: 0x15121C, line: 0x0E0B12, nose: 0xE59AAE, lid: 0xE2A6BA,
            eyes: [(65.1, 108.8), (134.9, 102.2)], half: 20, hinge: (170.0, 236.9),
            tail: [(178, 150), (181, 160), (184, 170), (194, 180), (196, 190), (194, 200), (188, 210), (191, 220), (180, 232)],
            ears: [(63, 42), (142, 36)]),
        cub("Rosé", "rose", base: 0xF7A8C4, light: 0xFFE3EE, shade: 0xD9709A, line: 0x9A3A62, nose: 0xF27A9A, lid: 0x9A3A62,
            eyes: [(67.3, 108.3), (132.7, 104.1)], half: 19, hinge: (171.5, 231.5),
            tail: [(192, 120), (192, 130), (182, 140), (179, 150), (182, 160), (184, 170), (186, 180), (184, 190), (182, 200), (179, 210), (174, 220)],
            ears: [(56, 39), (148, 36)],
            stars: [(20, 70, 6, 0xFFD6E6), (12, 160, 4, 0xFFFFFF), (206, 70, 4, 0xFFFFFF)])
    ]

    private static func cub(_ name: String, _ id: String, base: UInt32, light: UInt32, shade: UInt32, line: UInt32,
                            nose: UInt32, lid: UInt32, eyes: [(CGFloat, CGFloat)], half: CGFloat, hinge: (CGFloat, CGFloat),
                            tail: [(CGFloat, CGFloat)], ears: [(CGFloat, CGFloat)],
                            stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = []) -> Breed {
        var b = Breed(name: name, base: Color(hex: base), light: Color(hex: light), shade: Color(hex: shade),
                      mark: Color(hex: shade), line: Color(hex: line), detail: Color(hex: line),
                      eye: Color(hex: 0xFFB36B), nose: Color(hex: nose), pattern: .solid, id: id)
        func pts(_ list: [(CGFloat, CGFloat)]) -> [CGPoint] { list.map { CGPoint(x: $0.0, y: $0.1) } }
        b.glow = GlowLook(asset: id, lid: Color(hex: lid), stars: stars,
                          chip: [Color(hex: light), Color(hex: base), Color(hex: shade)],
                          prefix: "cubs", halo: false,
                          tailBase: CGPoint(x: hinge.0, y: hinge.1),
                          // painted tails show a seam if they swing far, so cubs sway gently
                          tailSwing: 0.6,
                          eyes: pts(eyes), eyeHalf: half,
                          paws: [CGPoint(x: 84, y: 236), CGPoint(x: 116, y: 236)],
                          tail: pts(tail), ears: pts(ears))
        return b
    }
}

extension CatArt {
    /// design units → points
    static func glowScale(_ g: Geo) -> CGFloat { g.u / 220 }

    /// Same layout rules as the classic cat, so comic words, "happy vibes" and touch all line up.
    func glowGeo(_ size: CGSize) -> Geo {
        let w = size.width, h = size.height
        let u: CGFloat = placement == .widget ? min(w, h) * 0.78
            : placement == .thumb ? min(w, h) * 0.80 : min(w * 0.88, h * 0.55)
        let k = u / 220
        // the cat spans x 8…212 in design units, so centre that
        let cx = w / 2 - 10 * k
        let floorY = placement == .widget ? h * 0.92 : placement == .thumb ? h * 0.93 : h * 0.72
        let bx = cx + lean.x * u * 0.02
        let r = 78 * k
        let hy = floorY + ((breed.glow?.eyeY ?? 98) - 242) * k + squish * u * 0.025
        return Geo(u: u, floorY: floorY, bx: bx, by: floorY - 52 * k, bRX: 92 * k, bRY: 52 * k,
                   hx: cx + lean.x * u * 0.04, hy: hy, r: r, ryT: r * 0.8, ryB: r * 0.6,
                   t0: CGPoint(x: bx + 60 * k, y: floorY - 20 * k),
                   t1: CGPoint(x: bx + 100 * k, y: floorY + 6 * k),
                   t2: CGPoint(x: bx + 10 * k, y: floorY + 6 * k))
    }

    /// point → design units
    private func glowLocal(_ p: CGPoint, _ g: Geo) -> CGPoint {
        let k = Self.glowScale(g)
        return CGPoint(x: (p.x - (g.bx - lean.x * g.u * 0.02)) / k + 100, y: (p.y - g.floorY) / k + 242)
    }

    func glowZoneAt(_ p: CGPoint, _ g: Geo) -> Zone? {
        guard let look = breed.glow else { return nil }
        let q = glowLocal(p, g)
        let x = q.x, y = q.y
        func near(_ c: CGPoint, _ d: CGFloat) -> Bool { hypot(x - c.x, y - c.y) < d }
        if look.paws.contains(where: { near($0, 17) }) { return .paws }
        if look.tail.contains(where: { near($0, look.halo ? 18 : 15) }) { return .tail }
        if look.ears.contains(where: { near($0, 18) }) { return .ears }
        let top = (look.ears.map(\.y).min() ?? 34) + 2
        guard x > 6, x < 194, y > top, y < 248 else { return nil }
        // head bands follow the eyes (Glow Fluff: eyes at 98 → forehead above 78, head down to 138)
        let ey = look.eyeY
        if y < ey + 40 {
            if y < ey - 20 { return .forehead }
            if abs(x - 100) < 30 && y > ey + 8 { return .chin }
            return .cheeks
        }
        if abs(x - 100) < 52 && y > ey + 52 { return .belly }
        return .back
    }

    func drawGlowCat(_ ctx: GraphicsContext, _ size: CGSize, _ look: GlowLook) {
        let g = makeGeo(size)
        let k = Self.glowScale(g)
        let ox = g.bx - lean.x * g.u * 0.02    // where design x = 100 lands (before lean)
        func sp(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + (x - 100) * k, y: g.floorY + (y - 242) * k) }
        let frame = CGRect(origin: sp(-60, -30), size: CGSize(width: 320 * k, height: 320 * k))
        func layer(_ part: String) -> GraphicsContext.ResolvedImage {
            ctx.resolve(Image("\(look.prefix)_\(look.asset)_\(part)"))
        }

        // twinkles behind the cat (Stardust), brighter while petted
        for (i, st) in look.stars.enumerated() where !silhouette {
            let tw = 0.65 + 0.35 * CGFloat(sin(clock * (2.4 + 3 * Double(intensity)) + Double(i) * 1.9))
            ctx.fill(ArtRender.sparkle(sp(st.0, st.1), st.2 * k * tw * (1 + 0.4 * intensity)), with: .color(Color(hex: st.3)))
        }

        // floor shadow stays put while the cat squishes
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 4 * k))
            l.fill(Path(ellipseIn: CGRect(x: sp(2, 0).x, y: sp(0, 240).y, width: 208 * k, height: 20 * k)),
                   with: .color(Color(hex: 0x7A3020).opacity(silhouette ? 0.10 : 0.20)))
            l.fill(Path(ellipseIn: CGRect(x: sp(16, 0).x, y: sp(0, 237).y, width: 168 * k, height: 10 * k)),
                   with: .color(Color(hex: 0x5A2018).opacity(silhouette ? 0.14 : 0.28)))
        }

        // squish and breathe from the floor up, lean a little towards the finger
        let breathe = 1 + 0.012 * CGFloat(sin(clock * 2 * .pi / 3.2))
        let sx = 1 + 0.05 * squish, sy = (1 - 0.06 * squish) * breathe
        var c = ctx
        c.translateBy(x: ox, y: g.floorY)
        c.rotate(by: .degrees(Double(lean.x) * 2.5))
        c.scaleBy(x: sx, y: sy)
        c.translateBy(x: -ox, y: -g.floorY)

        if silhouette {
            c.drawLayer { l in
                l.draw(layer("tail"), in: frame)
                l.draw(layer("body"), in: frame)
                l.blendMode = .sourceIn
                l.fill(Path(frame), with: .color(silhouetteColor))
            }
            return
        }

        // tail sways around where it leaves the body; faster when annoyed
        let ang = (CGFloat(sin(tailPhase)) * (0.05 + 0.05 * intensity) + CGFloat(sin(tailPhase * 2)) * 0.09 * irritation) * look.tailSwing
        let base = sp(look.tailBase.x, look.tailBase.y)
        // The tail bends rather than turning stiffly: it stays still where it touches the body and
        // swings fully at the tip, so no gap opens at the joint. The painted tail also holds a strip
        // of body fur along its edge; that strip touches the body, so it stays put too. The glow
        // around the tail bends with it.
        c.drawLayer { l in
            if ang != 0, #available(iOS 17, *), let bend = TailBend.weights(look) {
                let cell = frame.width / CGFloat(TailBend.cells)
                l.addFilter(.distortionShader(
                    ShaderLibrary.tailBend(.float2(base), .float(Float(ang)), .float2(frame.origin), .float(Float(cell)),
                                           .float(Float(TailBend.cells)), .floatArray(bend)),
                    maxSampleOffset: CGSize(width: 24 * k, height: 24 * k)))
            }
            if look.halo { l.draw(layer("glow"), in: frame) }
            l.draw(layer("tail"), in: frame)
        }
        c.draw(layer("body"), in: frame)

        // the face is drawn on top of the body in layers:
        //   normal = eyes + mouth · purring = purr (closed ^ ^ eyes) + mouth
        //   meowing = eyes + meow (open mouth) · annoyed = shush_eyes + shush_mouth
        let blinkT = clock.truncatingRemainder(dividingBy: 4.3)
        let blink: CGFloat = blinkT < 0.14 ? CGFloat(abs(blinkT - 0.07) / 0.07) : 1
        let annoyed = irritation > 0.5
        let open = max(0, 1 - intensity * 1.4) * blink
        // a later copy's eye colour (hue turn); Uncommon and up: the second eye has its own colour
        let eyeXs = look.eyes.map { sp($0.x, 0).x }
        func column(_ i: Int) -> CGRect {
            let left = i == 0 ? frame.minX : (eyeXs[i - 1] + eyeXs[i]) / 2
            let right = i == eyeXs.count - 1 ? frame.maxX : (eyeXs[i] + eyeXs[i + 1]) / 2
            return CGRect(x: left, y: frame.minY, width: right - left, height: frame.height)
        }
        func eyes(_ l: GraphicsContext, _ part: String) {
            let h1 = breed.tint?.hue, h2 = breed.tint?.hue2 ?? h1
            guard h1 != nil else { l.draw(layer(part), in: frame); return }
            for i in look.eyes.indices {
                l.drawLayer { e in
                    e.clip(to: Path(column(i)))
                    if let h = i == 0 ? h1 : h2 { e.addFilter(.hueRotation(.degrees(h))) }
                    e.draw(layer(part), in: frame)
                }
            }
        }

        if annoyed {
            c.drawLayer { l in eyes(l, "shush_eyes") }
        } else if open < 0.15 {
            c.draw(layer("purr"), in: frame)
        } else if open >= 0.98 {
            c.drawLayer { l in eyes(l, "eyes") }   // fully open: no lid, so the soft eye glow stays round
        } else {
            c.drawLayer { l in
                // erase everything above each eye's lid with a soft edge (a hard clip left a straight line);
                // each eye gets its own column, so eyes at different heights close together
                let soft = 3 * k
                eyes(l, "eyes")
                l.blendMode = .destinationOut
                for (i, e) in look.eyes.enumerated() {
                    let col = column(i)
                    let eyeTop = sp(0, e.y - look.eyeHalf).y, eyeBottom = sp(0, e.y + look.eyeHalf).y
                    let lid = eyeTop + (1 - open) * (eyeBottom - eyeTop) * 0.75
                    l.fill(Path(CGRect(x: col.minX, y: frame.minY, width: col.width, height: lid - soft - frame.minY)),
                           with: .color(.black))
                    l.fill(Path(CGRect(x: col.minX, y: lid - soft, width: col.width, height: soft * 2)),
                           with: .linearGradient(Gradient(colors: [.black, .clear]),
                                                 startPoint: CGPoint(x: 0, y: lid - soft), endPoint: CGPoint(x: 0, y: lid + soft)))
                }
            }
        }
        c.draw(layer(annoyed ? "shush_mouth" : meow ? "meow" : "mouth"), in: frame)
    }
}

/// How much each spot of a painted tail moves as it sways: 0 where it touches the body, rising to 1
/// well away from it (a grid over the 320-unit art, worked out once per cat from the body layer).
enum TailBend {
    static let cells = 80      // 4 design units each
    private static var cache: [String: [Float]] = [:]
    private static let lock = NSLock()

    static func weights(_ look: GlowLook) -> [Float]? {
        let name = "\(look.prefix)_\(look.asset)_body"
        lock.lock(); defer { lock.unlock() }
        if let w = cache[name] { return w }
        guard let img = UIImage(named: name)?.cgImage else { return nil }
        let n = cells
        var alpha = [UInt8](repeating: 0, count: n * n)
        guard let ctx = CGContext(data: &alpha, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: n, height: n))   // rows come out top-down
        // distance to the body in cells (two-pass chamfer)
        var d = alpha.map { $0 > 90 ? Float(0) : Float(1e6) }
        let diag: Float = 1.414
        for y in 0..<n { for x in 0..<n {
            var v = d[y * n + x]
            if x > 0 { v = min(v, d[y * n + x - 1] + 1) }
            if y > 0 {
                v = min(v, d[(y - 1) * n + x] + 1)
                if x > 0 { v = min(v, d[(y - 1) * n + x - 1] + diag) }
                if x < n - 1 { v = min(v, d[(y - 1) * n + x + 1] + diag) }
            }
            d[y * n + x] = v
        } }
        for y in stride(from: n - 1, through: 0, by: -1) { for x in stride(from: n - 1, through: 0, by: -1) {
            var v = d[y * n + x]
            if x < n - 1 { v = min(v, d[y * n + x + 1] + 1) }
            if y < n - 1 {
                v = min(v, d[(y + 1) * n + x] + 1)
                if x < n - 1 { v = min(v, d[(y + 1) * n + x + 1] + diag) }
                if x > 0 { v = min(v, d[(y + 1) * n + x - 1] + diag) }
            }
            d[y * n + x] = v
        } }
        // Glow tails are long and fluffy: they reach full swing 40 units out; the cubs' short tails by 24
        let reach: Float = look.halo ? 40 : 24
        let unit = Float(320) / Float(n)
        let w = d.map { v -> Float in
            let t = max(0, min(1, (v * unit - 2) / (reach - 2)))
            return t * t * (3 - 2 * t)
        }
        cache[name] = w
        return w
    }
}


// MARK: - Sparkles while petting (Glow Fluff)

/// A sparkle that flies out from under the finger while a Glow Fluff cat is petted.
/// Positions are in screen points; ContentView moves them, PetSparkle.draw paints them over the cat.
struct PetSparkle {
    var x: CGFloat, y: CGFloat
    /// points per second
    var vx: CGFloat, vy: CGFloat
    var age: Double = 0
    var life: Double
    var size: CGFloat
    var color: UInt32
    /// radians per second
    var spin: Double
    /// twinkle beat offset
    var beat: Double
    /// a four-point star, or else a round speck of glitter
    var star: Bool

    /// at most this many on screen, so the cat stays smooth
    static let cap = 80

    /// A new sparkle at the finger, flying up and out.
    static func make(at p: CGPoint, colors: [UInt32], burst: Bool = false) -> PetSparkle {
        let speed: CGFloat = burst ? 1.4 : 1
        // a few big ones among the small, so they read from across the screen
        let big = Double.random(in: 0...1) < 0.3
        return PetSparkle(x: p.x + .random(in: -28...28), y: p.y + .random(in: -20...20),
                          vx: .random(in: -170...170) * speed, vy: .random(in: -340 ... -170) * speed,
                          life: .random(in: 1.6...2.6), size: big ? .random(in: 13...19) : .random(in: 6...11),
                          color: colors.randomElement() ?? 0xFFFFFF,
                          spin: .random(in: -3...3), beat: .random(in: 0...6.3),
                          star: Double.random(in: 0...1) < 0.7)
    }

    /// One frame: drift up and out, slowing down, then fall a little.
    mutating func step(_ dt: Double) {
        age += dt
        let t = CGFloat(dt)
        x += vx * t
        y += vy * t
        // slow down gently but keep rising, so they float up into the background
        vx *= 1 - 1.1 * t
        vy = vy * (1 - 0.9 * t) + 25 * t
    }

    static func draw(_ list: [PetSparkle], in ctx: GraphicsContext) {
        guard !list.isEmpty else { return }
        func look(_ s: PetSparkle) -> (fade: Double, r: CGFloat) {
            let t = s.age / s.life
            let fade = min(1, s.age / 0.08) * (t < 0.6 ? 1 : max(0, (1 - t) / 0.4))
            let tw = 0.7 + 0.3 * sin(s.age * 16 + s.beat)
            return (fade, s.size * CGFloat(tw) * CGFloat(1 - 0.3 * t))
        }
        for s in list {
            let (fade, r) = look(s)
            var g = ctx
            g.opacity = fade
            g.translateBy(x: s.x, y: s.y)
            // a soft coloured glow behind it: a radial gradient, not a blur, which made the
            // annoyed face lag on Glow Fluff (a full-screen blur pass every frame)
            let glow = r * 1.5
            g.fill(Path(ellipseIn: CGRect(x: -glow, y: -glow, width: glow * 2, height: glow * 2)),
                   with: .radialGradient(Gradient(colors: [Color(hex: s.color).opacity(0.5), Color(hex: s.color).opacity(0)]),
                                         center: .zero, startRadius: 0, endRadius: glow))
            if s.star {
                g.rotate(by: .radians(s.spin * s.age))
                g.fill(ArtRender.sparkle(.zero, r), with: .color(Color(hex: s.color)))
                g.fill(ArtRender.sparkle(.zero, r * 0.45), with: .color(.white))
            } else {
                let d = r * 0.7
                g.fill(Path(ellipseIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)), with: .color(Color(hex: s.color)))
                g.fill(Path(ellipseIn: CGRect(x: -d / 5, y: -d / 5, width: d / 2.5, height: d / 2.5)), with: .color(.white))
            }
        }
    }
}
