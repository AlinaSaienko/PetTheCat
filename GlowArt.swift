import SwiftUI

// Pre-rendered cats: Glow Fluff and Wild Cubs (shared by the app and the widget).
//
// Their soft, painted fur can't be drawn live with Canvas, so it is rendered ahead of time
// in layers: <prefix>_<id>_tail, <prefix>_<id>_body (paws, nose, mouth, whiskers, and fur where
// the eyes are) and <prefix>_<id>_eyes; Glow Fluff also has a soft halo, glow_<id>_glow.
//   Glow Fluff: tools/glow/render.html → glow_<id>_…   Wild Cubs: Figma AI art cut into layers → cubs_<id>_…
// Each layer covers the design area x −60…260, y −30…290 (room for the blur, so no edge shows); the cat sits on the floor at
// y ≈ 242, centred on x = 100. Here we place, squish, blink and sway those layers.

struct GlowLook {
    /// image name part: "peach" → glow_peach_body …
    let asset: String
    /// colour of the closed "^ ^" eyes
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
    /// half the width of the closed "^ ^" eyes
    var lidHalf: CGFloat = 11
    /// touch spots, design units
    var paws: [CGPoint] = [CGPoint(x: 80, y: 237), CGPoint(x: 120, y: 237)]
    var tail: [CGPoint] = [(168, 222), (186, 224), (198, 236), (194, 247), (174, 253), (150, 254), (132, 252)].map { CGPoint(x: $0.0, y: $0.1) }
    var ears: [CGPoint] = [CGPoint(x: 46, y: 34), CGPoint(x: 154, y: 34)]

    /// average eye height (the head zones are worked out from it)
    var eyeY: CGFloat { eyes.map(\.y).reduce(0, +) / CGFloat(max(1, eyes.count)) }
}

extension Breed {
    static let glowFluff: [Breed] = [
        glow("Peach Puff", "peach", base: 0xFFB27D, light: 0xFFD9B8, shade: 0xF08A5A, line: 0xB8582E, nose: 0xF06A7A, lid: 0xB8582E),
        glow("Coral Ember", "coral", base: 0xFF5E3A, light: 0xFF9A6B, shade: 0xE2401F, line: 0x8F2410, nose: 0xFFB7A8, lid: 0x8F2410),
        glow("Bubblegum", "bubblegum", base: 0xF79AD7, light: 0xFFD3F0, shade: 0xD872C4, line: 0x9A3F86, nose: 0xE2557E, lid: 0x9A3F86),
        glow("Mint Sherbet", "mint", base: 0xA8F0C6, light: 0xE6FFF1, shade: 0x7FD9B5, line: 0x3F8F72, nose: 0xF27A8E, lid: 0x3F8F72),
        glow("Vanilla Cloud", "vanilla", base: 0xFFEADB, light: 0xFFFFFF, shade: 0xD9AE9C, line: 0xA8857A, nose: 0xF58AA0, lid: 0xA8857A),
        glow("Stardust", "stardust", base: 0x4A1C82, light: 0x8B5CD6, shade: 0x1E0A3C, line: 0x5B2AA0, nose: 0xFF8FB8, lid: 0xFF8FB8,
             stars: [(22, 40, 7, 0xFFF6D8), (178, 52, 5, 0xFFFFFF), (190, 150, 6, 0xFFE8A8), (10, 140, 4, 0xFFFFFF)])
    ]

    private static func glow(_ name: String, _ id: String, base: UInt32, light: UInt32, shade: UInt32, line: UInt32,
                             nose: UInt32, lid: UInt32, stars: [(CGFloat, CGFloat, CGFloat, UInt32)] = []) -> Breed {
        var b = Breed(name: name, base: Color(hex: base), light: Color(hex: light), shade: Color(hex: shade),
                      mark: Color(hex: shade), line: Color(hex: line), detail: Color(hex: line),
                      eye: Color(hex: 0xFFB36B), nose: Color(hex: nose), pattern: .solid, id: id)
        b.glow = GlowLook(asset: id, lid: Color(hex: lid), stars: stars, chip: [Color(hex: light), Color(hex: base), Color(hex: shade)])
        return b
    }

    // Wild Cubs: anime big-cat babies (Figma AI art, cut into layers). Eye, tail and ear spots
    // were measured on the layers (design units).
    static let wildCubs: [Breed] = [
        cub("Tora", "tiger", base: 0xF4A04A, light: 0xFFEBD2, shade: 0xB8621F, line: 0x6E3A14, nose: 0xF28B8B, lid: 0x5A2A12,
            eyes: [(64.5, 113.5), (135.5, 112.1)], half: 20, hinge: (169.8, 232.3),
            tail: [(174, 170), (176, 180), (180, 190), (180, 200), (179, 210), (177, 220), (174, 230)],
            ears: [(54, 38), (146, 36)]),
        cub("Sunny", "lion", base: 0xF2B65A, light: 0xFFF0D6, shade: 0xC9822E, line: 0x7A4A18, nose: 0xF29A8B, lid: 0x6A3A14,
            eyes: [(67.4, 119.8), (132.6, 121.2)], half: 17, hinge: (168.4, 227.4),
            tail: [(174, 169), (175, 179), (175, 189), (173, 199), (169, 209), (168, 219)],
            ears: [(50, 42), (150, 42)]),
        cub("Dotty", "leopard", base: 0xF0CF8A, light: 0xFFF4DE, shade: 0x8A5A2A, line: 0x6A4420, nose: 0xF29A9A, lid: 0x5A3A1A,
            eyes: [(64.3, 114.4), (135.7, 113.4)], half: 20, hinge: (169.4, 229.3),
            tail: [(176, 166), (177, 176), (180, 186), (185, 196), (183, 206), (179, 216), (176, 226), (171, 236)],
            ears: [(54, 38), (147, 36)]),
        cub("Mocha", "puma", base: 0xD9A877, light: 0xFBEBD8, shade: 0x8E5E36, line: 0x5A3620, nose: 0xE8908C, lid: 0x5A3620,
            eyes: [(68.2, 108.5), (131.8, 106.6)], half: 19, hinge: (171.3, 231.1),
            tail: [(179, 169), (182, 179), (184, 189), (186, 199), (183, 209), (180, 219), (176, 229)],
            ears: [(56, 40), (147, 36)]),
        cub("Shadow", "panther", base: 0x2E2838, light: 0x4A4258, shade: 0x15121C, line: 0x0E0B12, nose: 0xE59AAE, lid: 0xE2A6BA,
            eyes: [(65.1, 108.8), (134.9, 102.2)], half: 20, hinge: (170.0, 236.9),
            tail: [(181, 155), (182, 165), (186, 175), (196, 185), (196, 195), (191, 205), (184, 215), (180, 225), (174, 235)],
            ears: [(63, 42), (142, 36)]),
        cub("Rosé", "rose", base: 0xF7A8C4, light: 0xFFE3EE, shade: 0xD9709A, line: 0x9A3A62, nose: 0xF27A9A, lid: 0x9A3A62,
            eyes: [(67.3, 108.3), (132.7, 104.1)], half: 19, hinge: (171.5, 231.5),
            tail: [(188, 119), (188, 129), (183, 139), (175, 149), (179, 159), (184, 169), (186, 179), (185, 189), (180, 199), (176, 209), (172, 219)],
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
                          eyes: pts(eyes), eyeHalf: half, lidHalf: half * 0.7,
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
        if look.tail.contains(where: { near($0, 15) }) { return .tail }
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
        let ang = (CGFloat(sin(tailPhase)) * (0.05 + 0.05 * intensity) + CGFloat(sin(tailPhase * 2)) * 0.14 * irritation) * look.tailSwing
        let base = sp(look.tailBase.x, look.tailBase.y)
        // the soft glow around body and tail stays put; only the tail itself sways
        if look.halo { c.draw(layer("glow"), in: frame) }
        c.drawLayer { l in
            l.translateBy(x: base.x, y: base.y)
            l.rotate(by: .radians(Double(ang)))
            l.translateBy(x: -base.x, y: -base.y)
            l.draw(layer("tail"), in: frame)
        }
        c.draw(layer("body"), in: frame)

        // eyes: close happily while purring, blink now and then, half-shut when annoyed
        let blinkT = clock.truncatingRemainder(dividingBy: 4.3)
        let blink: CGFloat = blinkT < 0.14 ? CGFloat(abs(blinkT - 0.07) / 0.07) : 1
        let openBase: CGFloat = irritation > 0.5 ? 0.55 : max(0, 1 - intensity * 1.4)
        let open = openBase * blink
        if open >= 0.15 {
            if open >= 0.98 {
                c.draw(layer("eyes"), in: frame)   // fully open: no lid, so the soft eye glow stays round
            } else {
                c.drawLayer { l in
                    // erase everything above each eye's lid with a soft edge (a hard clip left a straight line);
                    // each eye gets its own column, so eyes at different heights close together
                    let soft = 3 * k
                    l.draw(layer("eyes"), in: frame)
                    l.blendMode = .destinationOut
                    let xs = look.eyes.map { sp($0.x, 0).x }
                    for (i, e) in look.eyes.enumerated() {
                        let left = i == 0 ? frame.minX : (xs[i - 1] + xs[i]) / 2
                        let right = i == xs.count - 1 ? frame.maxX : (xs[i] + xs[i + 1]) / 2
                        let eyeTop = sp(0, e.y - look.eyeHalf).y, eyeBottom = sp(0, e.y + look.eyeHalf).y
                        let lid = eyeTop + (1 - open) * (eyeBottom - eyeTop) * 0.75
                        l.fill(Path(CGRect(x: left, y: frame.minY, width: right - left, height: lid - soft - frame.minY)),
                               with: .color(.black))
                        l.fill(Path(CGRect(x: left, y: lid - soft, width: right - left, height: soft * 2)),
                               with: .linearGradient(Gradient(colors: [.black, .clear]),
                                                     startPoint: CGPoint(x: 0, y: lid - soft), endPoint: CGPoint(x: 0, y: lid + soft)))
                    }
                }
            }
            if irritation > 0.5 {   // cross little brows
                let k2 = look.eyeHalf / 19
                for (i, e) in look.eyes.enumerated() {
                    let s: CGFloat = i == 0 ? -1 : 1    // outer side of this eye
                    var p = Path()
                    p.move(to: sp(e.x + s * 12 * k2, e.y - 22 * k2))
                    p.addLine(to: sp(e.x - s * 10 * k2, e.y - 16 * k2))
                    c.stroke(p, with: .color(look.lid.opacity(0.8)), style: StrokeStyle(lineWidth: 2.4 * k, lineCap: .round))
                }
            }
        } else {
            let content = intensity > 0.4
            let d = look.lidHalf / 11
            for e in look.eyes {
                let y = e.y + 2 * d
                var p = Path()
                p.move(to: sp(e.x - look.lidHalf, y))
                p.addQuadCurve(to: sp(e.x + look.lidHalf, y), control: sp(e.x, y + (content ? -12 : 8) * d))
                c.stroke(p, with: .color(look.lid), style: StrokeStyle(lineWidth: 2.6 * k, lineCap: .round))
            }
        }
    }
}
