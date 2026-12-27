import SwiftUI
import UIKit

// Pre-rendered cats: Glow Fluff, Wild Cubs and the painted classic and Christmas cats (shared by the app and the widget).
//
// Their soft, painted fur can't be drawn live with Canvas, so it is rendered ahead of time
// in layers: <prefix>_<id>_tail, <prefix>_<id>_body (paws, nose, whiskers, and fur where the eyes and mouth are)
// and the face parts: _eyes, _mouth, _purr (closed eyes), _meow (open mouth), _shush_eyes and _shush_mouth.
// Glow Fluff also has a soft halo, glow_<id>_glow.
// Glow Fluff and the painted classic and Christmas cats also have in-between faces: _half_ and _almost_ (eyes closing, each in _lids and _eyes),
// _meowstart (mouth just opening), _shhstart_eyes and _shhstart_mouth (a little annoyed).
//   Glow Fluff: tools/glow/render.html → glow_<id>_…   Wild Cubs: Figma AI art cut into layers → cubs_<id>_…
//   Classic + Christmas (1.4): Figma AI art cut into layers by tools/paint/paint.py → paint_<id>_…
// Each layer covers the design area x −60…260, y −30…290 (room for the blur, so no edge shows); the cat sits on the floor at
// y ≈ 242, centred on x = 100. Their face parts are only the face box of that area (GlowLook.faceBox), so they load fast.
// Here we place, squish, blink and sway those layers.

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
    /// Painted Christmas cats: where the outfit parts that take a later copy's colour are (design units).
    /// They are in the <prefix>_<id>_accent and _tail_accent layers, grey, and get tinted here.
    var accent: CGRect? = nil
    /// nose centre, design units (Reindeer's nose glows)
    var nose: CGPoint? = nil
    /// has the painted in-between faces (half_, almost_, meowstart, shhstart_), so its face changes in steps
    var steps = false
    /// the part of the design area that the face pictures cover, if not all of it
    var faceBox: CGRect? = nil
    /// px 384…896 × 320…768 of the 1280 px layers (FACE in tools/paint/paint.py and glow.py)
    static let croppedFace = CGRect(x: 36, y: 50, width: 128, height: 112)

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
                          petSparkles: sparkles, steps: true, faceBox: GlowLook.croppedFace)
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

// MARK: - Classic and Christmas cats, painted (1.4)

/// Where things are on a painted cat's layers (design units), measured when the art was cut (tools/paint/paint.py).
struct Painted {
    let eyes: [(CGFloat, CGFloat)]
    let half: CGFloat
    let hinge: (CGFloat, CGFloat)
    let tail: [(CGFloat, CGFloat)]
    let ears: [(CGFloat, CGFloat)]
    let nose: (CGFloat, CGFloat)
    var accent: (CGFloat, CGFloat, CGFloat, CGFloat)? = nil

    static let all: [String: Painted] = [
        "blue": Painted(eyes: [(72.2, 96.2), (128.0, 102.1)], half: 14.5, hinge: (165.6, 213.5),
                       tail: [(189.3, 125.2), (186.7, 144.2), (179.7, 163.2), (181.6, 182.2), (179.6, 201.2), (174.0, 220.2)],
                       ears: [(53.2, 29.2), (169.5, 48.5)], nose: (97.2, 109.2)),
        "siamese": Painted(eyes: [(73.9, 110.7), (126.1, 103.5)], half: 14.7, hinge: (154.6, 205.9),
                       tail: [(184.4, 129.7), (180.9, 148.7), (174.9, 167.7), (172.6, 186.7), (169.1, 205.7), (159.4, 224.7)],
                       ears: [(32.0, 49.8), (141.2, 28.8)], nose: (100.0, 115.4)),
        "ginger": Painted(eyes: [(71.3, 105.0), (129.0, 105.0)], half: 15.2, hinge: (167.7, 239.6),
                       tail: [(191.8, 124.0), (184.1, 143.0), (185.1, 162.0), (183.6, 181.0), (180.0, 200.0), (172.9, 219.0)],
                       ears: [(41.5, 39.2), (153.0, 34.0)], nose: (101.2, 115.6)),
        "black": Painted(eyes: [(70.3, 102.4), (129.7, 111.8)], half: 15.1, hinge: (160.2, 239.6),
                       tail: [(190.6, 130.9), (186.2, 149.9), (180.4, 168.9), (180.3, 187.8), (176.1, 206.8), (163.6, 225.8)],
                       ears: [(53.5, 28.0), (176.8, 45.5)], nose: (97.6, 117.1)),
        "white": Painted(eyes: [(73.9, 120.2), (126.1, 113.0)], half: 13.1, hinge: (156.0, 239.6),
                       tail: [(181.5, 139.2), (179.4, 158.2), (172.9, 177.2), (172.1, 196.2), (168.5, 215.2)],
                       ears: [(32.8, 59.4), (147.8, 43.9)], nose: (99.5, 125.4)),
        "greytabby": Painted(eyes: [(73.6, 102.8), (126.4, 108.8)], half: 13.4, hinge: (156.3, 239.6),
                       tail: [(183.8, 130.9), (182.2, 149.9), (174.0, 168.9), (173.4, 187.8), (170.9, 206.8), (161.5, 225.8)],
                       ears: [(55.0, 36.8), (165.2, 52.2)], nose: (98.3, 118.3)),
        "gingerbread": Painted(eyes: [(70.1, 103.8), (129.9, 114.5)], half: 14.5, hinge: (157.5, 239.6),
                       tail: [(182.3, 138.9), (181.9, 157.9), (173.3, 176.9), (171.8, 195.9), (167.8, 214.9)],
                       ears: [(52.8, 31.2), (169.0, 52.0)], nose: (97.9, 119.2),
                       accent: (86.8, 164.8, 100.2, 194.8)),
        "reindeer": Painted(eyes: [(71.0, 113.0), (129.2, 109.5)], half: 14.2, hinge: (160.5, 239.6),
                       tail: [(180.8, 136.3), (177.2, 155.3), (171.5, 174.3), (172.1, 193.3), (168.8, 212.3)],
                       ears: [(47.0, 51.2), (153.2, 51.2)], nose: (100.7, 119.4),
                       accent: (70.8, 151.5, 131.8, 164.0)),
        "elf": Painted(eyes: [(75.8, 120.6), (124.5, 127.8)], half: 13.1, hinge: (153.1, 239.6),
                       tail: [(178.5, 146.8), (170.3, 165.8), (169.1, 184.8), (169.2, 203.8), (164.6, 222.8)],
                       ears: [(51.8, 64.2), (148.5, 64.2)], nose: (97.6, 132.0),
                       accent: (80.0, 12.2, 164.8, 78.0)),
        "frost": Painted(eyes: [(72.7, 118.0), (127.3, 112.1)], half: 13.8, hinge: (158.3, 239.6),
                       tail: [(188.0, 137.0), (181.9, 156.0), (176.8, 175.0), (176.8, 194.0), (171.8, 213.0), (162.5, 232.0)],
                       ears: [(48.7, 55.0), (151.3, 55.0)], nose: (102.4, 124.4),
                       accent: (28.0, 145.2, 139.0, 220.5)),
        "cocoa": Painted(eyes: [(72.2, 98.6), (128.0, 104.5)], half: 14.7, hinge: (162.2, 215.9),
                       tail: [(185.3, 127.5), (183.7, 146.5), (174.8, 165.5), (177.0, 184.5), (174.5, 203.5), (166.1, 222.5)],
                       ears: [(54.5, 34.8), (166.2, 48.0)], nose: (98.3, 112.8),
                       accent: (49.8, 146.8, 157.8, 215.2)),
        "midnight": Painted(eyes: [(69.8, 121.1), (130.4, 119.9)], half: 14.7, hinge: (154.5, 239.6),
                       tail: [(193.7, 145.1), (179.1, 164.1), (179.8, 183.1), (178.1, 202.1), (172.0, 221.1)],
                       ears: [(33.5, 44.8), (163.0, 41.2)], nose: (100.7, 130.1),
                       accent: (26.2, 27.5, 220.0, 233.8))
    ]
}

extension Breed {
    /// The same cat, drawn from its painted layers (paint_<id>_…) instead of shapes. Name, colours and id stay,
    /// so the collection, copies and the widget don't change.
    func painted() -> Breed {
        guard let m = Painted.all[id] else { return self }
        func pts(_ list: [(CGFloat, CGFloat)]) -> [CGPoint] { list.map { CGPoint(x: $0.0, y: $0.1) } }
        var b = self
        b.glow = GlowLook(asset: id, lid: line, chip: [light, base, shade], prefix: "paint", halo: false,
                          tailBase: CGPoint(x: m.hinge.0, y: m.hinge.1),
                          // painted tails show a seam if they swing far
                          tailSwing: 0.55,
                          eyes: pts(m.eyes), eyeHalf: m.half,
                          tail: pts(m.tail), ears: pts(m.ears),
                          accent: m.accent.map { CGRect(x: $0.0, y: $0.1, width: $0.2 - $0.0, height: $0.3 - $0.1) },
                          nose: CGPoint(x: m.nose.0, y: m.nose.1), steps: true,
                          faceBox: GlowLook.croppedFace)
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
            : placement == .thumb ? min(w, h) * 0.80
            : placement == .room ? CatArt.roomFrame(size).u : min(w * 0.88, h * 0.55)
        let k = u / 220
        // the cat spans x 8…212 in design units, so centre that
        let cx = w / 2 - 10 * k
        let floorY = placement == .widget ? h * 0.92 : placement == .thumb ? h * 0.93
            : placement == .room ? CatArt.roomFrame(size).floorY : h * 0.72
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
            let name = "\(look.prefix)_\(look.asset)_\(part)"
            return ctx.resolve(FaceArt.image(name) ?? Image(name))
        }
        let face = look.faceBox.map { CGRect(origin: sp($0.minX, $0.minY), size: CGSize(width: $0.width * k, height: $0.height * k)) } ?? frame
        // A later copy of a painted Christmas cat: its outfit parts (grey in the accent layers) take the copy's
        // colour, or its gradient from top to bottom of those parts (Uncommon and up; Midnight Star's aurora).
        func tintAccent(_ into: GraphicsContext, _ part: String) {
            guard let box = look.accent, let t = breed.tint, t.hue == nil else { return }
            let colors = breed.outfit == "midnight" ? breed.auroraColors : t.gradient.map { Color(hex: $0) }
            let top = sp(0, box.minY).y, bottom = sp(0, box.maxY).y
            into.drawLayer { a in
                a.draw(layer(part), in: frame)
                a.blendMode = .multiply
                // only the outfit's own box is coloured: a fill over the whole picture left a faint line at its top
                // and bottom edges (part-covered edge pixels that the mask below doesn't clear)
                let area = Path(CGRect(x: sp(box.minX - 4, 0).x, y: top - 4 * k, width: (box.width + 8) * k, height: bottom - top + 8 * k))
                if colors.count > 1 {
                    a.fill(area, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: frame.midX, y: top),
                                                       endPoint: CGPoint(x: frame.midX, y: bottom)))
                } else {
                    a.fill(area, with: .color(colors.first ?? .white))
                }
                a.blendMode = .destinationIn
                a.draw(layer(part), in: frame)
            }
        }

        // twinkles behind the cat (Stardust), brighter while petted
        for (i, st) in look.stars.enumerated() where !silhouette {
            let tw = 0.65 + 0.35 * CGFloat(sin(clock * (2.4 + 3 * Double(intensity)) + Double(i) * 1.9))
            ctx.fill(ArtRender.sparkle(sp(st.0, st.1), st.2 * k * tw * (1 + 0.4 * intensity)), with: .color(Color(hex: st.3)))
        }

        // floor shadow stays put while the cat squishes (none in a bed)
        if !noShadow { ctx.drawLayer { l in
            l.addFilter(.blur(radius: 4 * k))
            l.fill(Path(ellipseIn: CGRect(x: sp(2, 0).x, y: sp(0, 240).y, width: 208 * k, height: 20 * k)),
                   with: .color(Color(hex: 0x7A3020).opacity(silhouette ? 0.10 : 0.20)))
            l.fill(Path(ellipseIn: CGRect(x: sp(16, 0).x, y: sp(0, 237).y, width: 168 * k, height: 10 * k)),
                   with: .color(Color(hex: 0x5A2018).opacity(silhouette ? 0.14 : 0.28)))
        } }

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
        // how far the tail swings (radians at the tip): a lazy swish at rest, livelier while petted, a lash when annoyed.
        // The wave itself runs on tailPhase, which speeds up the same way (ContentView.tick).
        let amp = (0.16 + 0.08 * intensity + 0.30 * irritation) * look.tailSwing
        let base = sp(look.tailBase.x, look.tailBase.y)
        // The tail bends rather than turning stiffly: it stays still where it touches the body and
        // swings fully at the tip, so no gap opens at the joint. The painted tail also holds a strip
        // of body fur along its edge; that strip touches the body, so it stays put too. The glow
        // around the tail bends with it.
        c.drawLayer { l in
            if amp != 0, #available(iOS 17, *), let bend = TailBend.weights(look) {
                let cell = frame.width / CGFloat(TailBend.cells)
                l.addFilter(.distortionShader(
                    ShaderLibrary.tailBend(.float2(base), .float(Float(amp)), .float(Float(tailPhase)), .float2(frame.origin),
                                           .float(Float(cell)), .float(Float(TailBend.cells)), .floatArray(bend)),
                    maxSampleOffset: CGSize(width: 40 * k, height: 40 * k)))
            }
            if look.halo { l.draw(layer("glow"), in: frame) }
            l.draw(layer("tail"), in: frame)
            tintAccent(l, "tail_accent")
        }
        c.draw(layer("body"), in: frame)
        tintAccent(c, "accent")
        // Reindeer: the nose glows, more while he purrs
        if breed.outfit == "reindeer", let n = look.nose {
            let glow = 0.35 + 0.65 * Double(intensity)
            c.drawLayer { l in
                l.addFilter(.blur(radius: 5 * k))
                l.fill(Path(ellipseIn: CGRect(x: sp(n.x - 11, 0).x, y: sp(0, n.y - 11).y, width: 22 * k, height: 22 * k)),
                       with: .color(Color(hex: 0xFF6B5E).opacity(0.45 * glow)))
            }
        }

        // the face is drawn on top of the body in layers:
        //   normal = eyes + mouth · purring = purr (closed ^ ^ eyes) + mouth
        //   meowing = eyes + meow (open mouth) · annoyed = shush_eyes + shush_mouth
        // Glow Fluff and painted cats go through their in-between faces on the way (look.steps)
        let blinkT = clock.truncatingRemainder(dividingBy: 4.3)
        let halfBlink = look.steps ? 0.09 : 0.07   // a little slower with steps, so the lids are seen moving
        let blink: CGFloat = blinkT < halfBlink * 2 ? CGFloat(abs(blinkT - halfBlink) / halfBlink) : 1
        let annoyed = irritation > (look.steps ? 0.62 : 0.5)
        let bothered = look.steps && !annoyed && irritation > 0.42   // on the way to annoyed, and back
        let open = (lids ?? max(0, 1 - intensity * 1.4)) * blink
        // a later copy's eye colour (hue turn); Uncommon and up: the second eye has its own colour
        let eyeXs = look.eyes.map { sp($0.x, 0).x }
        func column(_ i: Int) -> CGRect {
            let left = i == 0 ? frame.minX : (eyeXs[i - 1] + eyeXs[i]) / 2
            let right = i == eyeXs.count - 1 ? frame.maxX : (eyeXs[i] + eyeXs[i + 1]) / 2
            return CGRect(x: left, y: frame.minY, width: right - left, height: frame.height)
        }
        func eyes(_ l: GraphicsContext, _ part: String) {
            let h1 = breed.tint?.hue, h2 = breed.tint?.hue2 ?? h1
            guard h1 != nil else { l.draw(layer(part), in: face); return }
            for i in look.eyes.indices {
                l.drawLayer { e in
                    e.clip(to: Path(column(i)))
                    if let h = i == 0 ? h1 : h2 { e.addFilter(.hueRotation(.degrees(h))) }
                    e.draw(layer(part), in: face)
                }
            }
        }

        if annoyed {
            c.drawLayer { l in eyes(l, "shush_eyes") }
        } else if bothered {
            c.drawLayer { l in eyes(l, "shhstart_eyes") }
        } else if look.steps {
            // open → half closed → almost closed → closed. Near each edge the next picture fades in over the one before;
            // the edges keep clear of the values where `open` rests while a spot is petted (ears: 0.23).
            let edges: [CGFloat] = [0.78, 0.42, 0.12], fade: CGFloat = 0.04
            func step(_ i: Int, _ l: GraphicsContext) {
                switch i {
                case 0: eyes(l, "eyes")
                case 1: l.draw(layer("half_lids"), in: face); eyes(l, "half_eyes")
                case 2: l.draw(layer("almost_lids"), in: face); eyes(l, "almost_eyes")
                default: l.draw(layer("purr"), in: face)
                }
            }
            let now = edges.filter { open <= $0 - fade / 2 }.count   // steps fully reached
            c.drawLayer { l in step(now, l) }
            if now < edges.count, open < edges[now] + fade / 2 {
                var next = c
                next.opacity = Double((edges[now] + fade / 2 - open) / fade)
                next.drawLayer { l in step(now + 1, l) }
            }
        } else if open < 0.15 {
            c.draw(layer("purr"), in: face)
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
        let mouth = annoyed ? "shush_mouth" : bothered ? "shhstart_mouth"
            : meow ? (meowStart && look.steps ? "meowstart" : "meow") : "mouth"
        c.draw(layer(mouth), in: face)
    }
}

/// The face pictures of the cat on the pet screen, unpacked ahead of time. Without this each one was unpacked in the
/// middle of the animation the first time it showed, and the face changed late.
enum FaceArt {
    private static var ready: [String: Image] = [:]
    private static var cat = ""
    private static let lock = NSLock()

    static func image(_ name: String) -> Image? {
        lock.lock(); defer { lock.unlock() }
        return ready[name]
    }

    static func prepare(_ look: GlowLook?) async {
        guard let look, look.steps, begin(look.asset) else { return }
        let names = ["eyes", "mouth", "purr", "meow", "shush_eyes", "shush_mouth", "half_lids", "half_eyes", "almost_lids",
                     "almost_eyes", "meowstart", "shhstart_eyes", "shhstart_mouth"].map { "\(look.prefix)_\(look.asset)_\($0)" }
        let asset = look.asset
        await Task.detached(priority: .userInitiated) {
            var done: [String: Image] = [:]
            for n in names { if let img = UIImage(named: n)?.preparingForDisplay() { done[n] = Image(uiImage: img) } }
            finish(asset, done)
        }.value
    }

    /// false if this cat's pictures are there already (or on their way)
    private static func begin(_ asset: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard cat != asset else { return false }
        cat = asset
        ready = [:]   // one cat at a time, to keep memory low
        return true
    }

    private static func finish(_ asset: String, _ done: [String: Image]) {
        lock.lock(); defer { lock.unlock() }
        if cat == asset { ready = done }   // unless another cat was picked meanwhile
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
        // how far along the tail each spot is: 0 at the body, 1 at the tip (the tail cell farthest from the body),
        // so a wave can run from the base to the tip
        var tail = [UInt8](repeating: 0, count: n * n)
        if let timg = UIImage(named: "\(look.prefix)_\(look.asset)_tail")?.cgImage,
           let tctx = CGContext(data: &tail, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) {
            tctx.interpolationQuality = .high
            tctx.draw(timg, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        var tip: Float = 0
        for i in 0..<(n * n) where tail[i] > 60 && d[i] < 1e5 { tip = max(tip, d[i]) }
        let unit = Float(320) / Float(n)
        tip = max(tip, 10 / unit)       // a tail at least 10 units long
        let w = d.map { v -> Float in
            let t = max(0, min(1, (v - 0.5) / tip))
            return t
        }
        cache[name] = w
        return w
    }
}


// MARK: - Sparkles and Pet Magic while petting

/// One particle that flies out from under the finger while a cat is petted: a Glow Fluff cat's own
/// sparkles, or the Pet Magic it wears (hearts, snowflakes, paw prints …, see Magic in Catalog.swift).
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
    var shape: MagicShape

    /// at most this many on screen, so the cat stays smooth
    static let cap = 80

    /// A new particle at the finger, flying up and out. `index` steps through the colours for Rainbow Trail.
    static func make(at p: CGPoint, magic m: Magic, burst: Bool = false, index: Int = 0) -> PetSparkle {
        let speed: CGFloat = burst ? 1.4 : 1
        // a few big ones among the small, so they read from across the screen
        let big = Double.random(in: 0...1) < 0.3
        let color = m.cycle ? m.colors[index % max(1, m.colors.count)] : (m.colors.randomElement() ?? 0xFFFFFF)
        return PetSparkle(x: p.x + .random(in: -28...28) * m.drift, y: p.y + .random(in: -20...20) * m.drift,
                          vx: .random(in: -170...170) * speed * m.drift, vy: .random(in: -340 ... -170) * speed * m.rise,
                          life: .random(in: 1.6...2.6), size: (big ? .random(in: 13...19) : .random(in: 6...11)) * m.size,
                          color: color, spin: .random(in: -3...3) * m.spin, beat: .random(in: 0...6.3),
                          shape: m.shapes.randomElement() ?? .twinkle)
    }

    /// One frame: drift up and out, slowing down. Bubbles sway as they rise.
    mutating func step(_ dt: Double) {
        age += dt
        let t = CGFloat(dt)
        x += vx * t
        y += vy * t
        // bubbles and petals sway as they rise; fireflies wander
        if shape == .bubble || shape == .petal { x += CGFloat(sin(age * 3 + beat)) * 18 * t }
        if shape == .firefly {
            x += CGFloat(sin(age * 2.3 + beat)) * 30 * t
            y += CGFloat(cos(age * 1.7 + beat * 1.3)) * 22 * t
        }
        vx *= 1 - 1.1 * t
        vy = vy * (1 - 0.9 * t) + 25 * t
    }

    /// A looping show of a magic for previews (shop, picker), worked out from the time alone.
    static func preview(_ m: Magic, time: Double, in size: CGSize, count: Int = 16) -> [PetSparkle] {
        func rnd(_ i: Int, _ k: Int) -> Double {
            let v = sin(Double(i * 7919 + k * 104729) * 12.9898) * 43758.5453
            return v - v.rounded(.down)
        }
        let life = 2.2
        return (0..<count).map { i in
            let age = (time + Double(i) / Double(count) * life).truncatingRemainder(dividingBy: life)
            let start = CGPoint(x: size.width * (0.3 + 0.4 * rnd(i, 1)), y: size.height * (0.62 + 0.12 * rnd(i, 2)))
            var s = PetSparkle(x: start.x, y: start.y,
                               vx: CGFloat(rnd(i, 3) * 2 - 1) * 110 * m.drift, vy: -CGFloat(110 + 120 * rnd(i, 4)) * m.rise,
                               life: life, size: CGFloat(rnd(i, 5) < 0.3 ? 12 + 5 * rnd(i, 6) : 6 + 4 * rnd(i, 6)) * m.size,
                               color: m.cycle ? m.colors[i % m.colors.count] : m.colors[Int(rnd(i, 7) * Double(m.colors.count)) % m.colors.count],
                               spin: (rnd(i, 8) * 6 - 3) * m.spin, beat: rnd(i, 9) * 6.3,
                               shape: m.shapes[Int(rnd(i, 10) * Double(m.shapes.count)) % m.shapes.count])
            // move it along to its age in fixed steps (cheap: a few dozen per particle)
            var t = 0.0
            while t + 1.0 / 30 <= age { s.step(1.0 / 30); t += 1.0 / 30 }
            return s
        }
    }

    static func draw(_ list: [PetSparkle], in ctx: GraphicsContext) {
        for s in list {
            let t = s.age / s.life
            let fade = min(1, s.age / 0.08) * (t < 0.6 ? 1 : max(0, (1 - t) / 0.4))
            let tw = s.shape == .twinkle || s.shape == .speck || s.shape == .star || s.shape == .comet ? 0.7 + 0.3 * sin(s.age * 16 + s.beat) : 1
            let r = s.size * CGFloat(tw) * CGFloat(1 - 0.3 * t)
            // fireflies blink on and off, each on its own beat
            let blink = s.shape == .firefly ? max(0.08, sin(s.age * 4 + s.beat)) : 1
            guard fade > 0.01, r > 0.3 else { continue }
            var g = ctx
            g.opacity = fade * blink
            g.translateBy(x: s.x, y: s.y)
            let c = Color(hex: s.color)
            // a soft coloured glow behind it: a radial gradient, not a blur (a full-screen blur every frame lagged)
            let glow = r * 1.5
            if s.shape != .aurora && s.shape != .firefly { g.fill(Path(ellipseIn: CGRect(x: -glow, y: -glow, width: glow * 2, height: glow * 2)),
                   with: .radialGradient(Gradient(colors: [c.opacity(0.45), c.opacity(0)]), center: .zero, startRadius: 0, endRadius: glow)) }
            if s.shape == .comet {
                // a shooting star points the way it flies, its tail trailing behind
                g.rotate(by: .radians(atan2(Double(s.vy), Double(s.vx))))
            } else if s.shape == .confetti {
                // a paper flake tumbling: it turns and flips
                g.rotate(by: .radians(s.spin * s.age))
                g.scaleBy(x: CGFloat(cos(s.age * 7 + s.beat)), y: 1)
            } else if s.shape == .note || s.shape == .petal {
                g.rotate(by: .radians(sin(s.age * 2.5 + s.beat) * 0.35 + s.spin * s.age * 0.3))
            } else if s.shape != .bubble && s.shape != .firefly {
                g.rotate(by: .radians(s.spin * s.age))
            }
            drawShape(s.shape, r: r, color: c, in: g)
        }
    }

    /// One particle shape of radius `r` around (0, 0).
    static func drawShape(_ shape: MagicShape, r: CGFloat, color c: Color, in g: GraphicsContext) {
        func circle(_ x: CGFloat, _ y: CGFloat, _ rr: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - rr, y: y - rr, width: rr * 2, height: rr * 2))
        }
        switch shape {
        case .twinkle:
            g.fill(ArtRender.sparkle(.zero, r), with: .color(c))
            g.fill(ArtRender.sparkle(.zero, r * 0.45), with: .color(.white))
        case .speck:
            g.fill(circle(0, 0, r * 0.35), with: .color(c))
            g.fill(circle(0, 0, r * 0.14), with: .color(.white))
        case .star:
            var p = Path()
            for k in 0..<10 {
                let a = Double(k) * .pi / 5 - .pi / 2
                let rr = k % 2 == 0 ? r : r * 0.45
                let pt = CGPoint(x: CGFloat(cos(a)) * rr, y: CGFloat(sin(a)) * rr)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            g.fill(p, with: .color(c))
            g.fill(circle(0, 0, r * 0.16), with: .color(.white.opacity(0.9)))
        case .heart:
            var p = Path()
            p.move(to: CGPoint(x: 0, y: r * 0.9))
            p.addCurve(to: CGPoint(x: -r, y: -r * 0.2), control1: CGPoint(x: -r * 0.2, y: r * 0.55), control2: CGPoint(x: -r, y: r * 0.25))
            p.addCurve(to: CGPoint(x: 0, y: -r * 0.45), control1: CGPoint(x: -r, y: -r * 0.85), control2: CGPoint(x: -r * 0.15, y: -r * 0.95))
            p.addCurve(to: CGPoint(x: r, y: -r * 0.2), control1: CGPoint(x: r * 0.15, y: -r * 0.95), control2: CGPoint(x: r, y: -r * 0.85))
            p.addCurve(to: CGPoint(x: 0, y: r * 0.9), control1: CGPoint(x: r, y: r * 0.25), control2: CGPoint(x: r * 0.2, y: r * 0.55))
            p.closeSubpath()
            g.fill(p, with: .color(c))
            g.fill(circle(-r * 0.45, -r * 0.35, r * 0.15), with: .color(.white.opacity(0.85)))
        case .snowflake:
            var p = Path()
            for k in 0..<3 {
                let a = Double(k) * .pi / 3
                let dx = CGFloat(cos(a)) * r, dy = CGFloat(sin(a)) * r
                p.move(to: CGPoint(x: -dx, y: -dy)); p.addLine(to: CGPoint(x: dx, y: dy))
                // little branches near both tips
                for sgn in [CGFloat(1), -1] {
                    let tip = CGPoint(x: dx * 0.6 * sgn, y: dy * 0.6 * sgn)
                    for b in [Double.pi / 4, -Double.pi / 4] {
                        let ba = a + (sgn > 0 ? 0 : .pi) + b
                        p.move(to: tip); p.addLine(to: CGPoint(x: tip.x + CGFloat(cos(ba)) * r * 0.35, y: tip.y + CGFloat(sin(ba)) * r * 0.35))
                    }
                }
            }
            g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: max(1, r * 0.17), lineCap: .round))
        case .bubble:
            g.fill(circle(0, 0, r), with: .color(c.opacity(0.18)))
            g.stroke(circle(0, 0, r), with: .color(c), lineWidth: max(1, r * 0.13))
            g.fill(circle(-r * 0.38, -r * 0.38, r * 0.2), with: .color(.white.opacity(0.9)))
        case .paw:
            var pad = Path()
            pad.addEllipse(in: CGRect(x: -r * 0.5, y: -r * 0.05, width: r, height: r * 0.8))
            g.fill(pad, with: .color(c))
            for (x, y) in [(-0.62, -0.3), (-0.22, -0.68), (0.22, -0.68), (0.62, -0.3)] as [(CGFloat, CGFloat)] {
                g.fill(Path(ellipseIn: CGRect(x: x * r - r * 0.19, y: y * r - r * 0.24, width: r * 0.38, height: r * 0.48)), with: .color(c))
            }
        case .comet:
            // tail along −x (draw() turns it to trail behind the flight), star at the head
            var tail = Path()
            tail.move(to: CGPoint(x: 0, y: -r * 0.42))
            tail.addQuadCurve(to: CGPoint(x: -r * 4, y: 0), control: CGPoint(x: -r * 1.6, y: -r * 0.3))
            tail.addQuadCurve(to: CGPoint(x: 0, y: r * 0.42), control: CGPoint(x: -r * 1.6, y: r * 0.3))
            tail.closeSubpath()
            g.fill(tail, with: .linearGradient(Gradient(colors: [c.opacity(0.85), c.opacity(0)]),
                                               startPoint: .zero, endPoint: CGPoint(x: -r * 4, y: 0)))
            var star = Path()
            for k in 0..<10 {
                let a = Double(k) * .pi / 5
                let rr = k % 2 == 0 ? r : r * 0.45
                let pt = CGPoint(x: CGFloat(cos(a)) * rr, y: CGFloat(sin(a)) * rr)
                if k == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
            }
            star.closeSubpath()
            g.fill(star, with: .color(c))
            g.fill(circle(0, 0, r * 0.2), with: .color(.white))
        case .bauble:
            // a Christmas tree ball: gold cap and loop, a shine and a band
            g.fill(circle(0, r * 0.15, r * 0.78), with: .color(c))
            var band = Path()
            band.addArc(center: CGPoint(x: 0, y: r * 0.15), radius: r * 0.78, startAngle: .degrees(160), endAngle: .degrees(20), clockwise: true)
            g.stroke(band, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: r * 0.1, lineCap: .round, dash: [r * 0.12, r * 0.14]))
            g.fill(Path(roundedRect: CGRect(x: -r * 0.24, y: -r * 0.8, width: r * 0.48, height: r * 0.24), cornerRadius: r * 0.06),
                   with: .color(Color(hex: 0xE0B43A)))
            g.stroke(circle(0, -r * 0.92, r * 0.13), with: .color(Color(hex: 0xC9982A)), lineWidth: max(1, r * 0.07))
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.48, y: -r * 0.28, width: r * 0.26, height: r * 0.36)), with: .color(.white.opacity(0.75)))
        case .gingerman:
            // a chubby gingerbread man: one round silhouette with a darker baked edge, rosy cheeks,
            // a happy face, icing squiggles at the wrists and ankles and two gumdrop buttons
            let dough = Color(hex: 0xC8803F), edge = Color(hex: 0x8A4E22), white = Color.white
            let limbs: [(CGPoint, CGPoint, CGFloat)] = [
                (CGPoint(x: -0.2, y: -0.1), CGPoint(x: -0.74, y: -0.2), 0.3), (CGPoint(x: 0.2, y: -0.1), CGPoint(x: 0.74, y: -0.2), 0.3),
                (CGPoint(x: -0.16, y: 0.3), CGPoint(x: -0.32, y: 0.78), 0.32), (CGPoint(x: 0.16, y: 0.3), CGPoint(x: 0.32, y: 0.78), 0.32)]
            // the edge first, then the dough over it, so only the outer edge shows
            for (col, extra) in [(edge, CGFloat(0.1)), (dough, 0)] {
                g.fill(circle(0, -r * 0.5, r * (0.38 + extra / 2)), with: .color(col))
                g.fill(Path(roundedRect: CGRect(x: -r * (0.36 + extra / 2), y: -r * (0.22 + extra / 2),
                                                width: r * (0.72 + extra), height: r * (0.64 + extra)),
                            cornerRadius: r * (0.3 + extra / 2)), with: .color(col))
                for (p0, p1, w) in limbs {
                    var limb = Path()
                    limb.move(to: CGPoint(x: p0.x * r, y: p0.y * r))
                    limb.addLine(to: CGPoint(x: p1.x * r, y: p1.y * r))
                    g.stroke(limb, with: .color(col), style: StrokeStyle(lineWidth: r * (w + extra), lineCap: .round))
                }
            }
            let icing = StrokeStyle(lineWidth: max(1, r * 0.055), lineCap: .round, lineJoin: .round)
            for sx in [CGFloat(-1), 1] {
                var wrist = Path(), ankle = Path()
                for i in 0..<5 {
                    let wp = CGPoint(x: (sx * 0.58 + (i % 2 == 1 ? 0.04 : -0.03)) * r, y: (-0.33 + CGFloat(i) * 0.075) * r)
                    let ap = CGPoint(x: (sx * 0.17 + CGFloat(i) * 0.05 * sx) * r, y: (0.66 + (i % 2 == 1 ? 0.035 : -0.035)) * r)
                    if i == 0 { wrist.move(to: wp); ankle.move(to: ap) } else { wrist.addLine(to: wp); ankle.addLine(to: ap) }
                }
                g.stroke(wrist, with: .color(white), style: icing)
                g.stroke(ankle, with: .color(white), style: icing)
                g.fill(Path(ellipseIn: CGRect(x: (sx * 0.13 - 0.055) * r, y: (-0.55 - 0.065) * r, width: r * 0.11, height: r * 0.13)),
                       with: .color(Color(hex: 0x3A2414)))
                g.fill(circle((sx * 0.13 - 0.02) * r, -r * 0.575, r * 0.02), with: .color(white))
                g.fill(Path(ellipseIn: CGRect(x: (sx * 0.24 - 0.07) * r, y: (-0.43 - 0.06) * r, width: r * 0.14, height: r * 0.12)),
                       with: .color(Color(hex: 0xF28A8A).opacity(0.85)))
            }
            var smile = Path()
            smile.addArc(center: CGPoint(x: 0, y: -r * 0.42), radius: r * 0.11, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
            g.stroke(smile, with: .color(white), style: icing)
            for (y, col) in [(CGFloat(-0.06), c), (0.18, Color(hex: 0x3E9E4F))] {
                g.fill(circle(0, y * r, r * 0.085), with: .color(col))
                g.fill(circle(-r * 0.025, (y - 0.03) * r, r * 0.025), with: .color(white.opacity(0.8)))
            }
        case .cookie:
            // a star-shaped gingerbread cookie with a baked edge, an icing outline and a candy in the middle
            func star(_ ro: CGFloat, _ ri: CGFloat) -> Path {
                var p = Path()
                for i in 0..<10 {
                    let rad = (i % 2 == 0 ? ro : ri) * r, a = Double(i) * .pi / 5
                    let pt = CGPoint(x: rad * CGFloat(sin(a)), y: -rad * CGFloat(cos(a)))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
                return p
            }
            let outer = star(0.85, 0.42)
            g.stroke(outer, with: .color(Color(hex: 0x8A4E22)), style: StrokeStyle(lineWidth: r * 0.22, lineJoin: .round))
            g.stroke(outer, with: .color(Color(hex: 0xD08A48)), style: StrokeStyle(lineWidth: r * 0.12, lineJoin: .round))
            g.fill(outer, with: .color(Color(hex: 0xD08A48)))
            g.stroke(star(0.58, 0.29), with: .color(.white), style: StrokeStyle(lineWidth: max(1, r * 0.06), lineCap: .round, lineJoin: .round))
            g.fill(circle(0, 0, r * 0.12), with: .color(c))
        case .wreath:
            // a green ring with berries and a bow
            let pine = Color(hex: 0x3E8E4F), dark = Color(hex: 0x2A6B3A)
            g.stroke(circle(0, 0, r * 0.62), with: .color(pine), lineWidth: r * 0.4)
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                g.fill(circle(CGFloat(cos(a)) * r * 0.66, CGFloat(sin(a)) * r * 0.66, r * 0.13), with: .color(dark))
            }
            for (x, y) in [(-0.55, -0.35), (0.6, -0.25), (0.1, -0.68)] as [(CGFloat, CGFloat)] {
                g.fill(circle(x * r, y * r, r * 0.1), with: .color(Color(hex: 0xE0413A)))
            }
            var bow = Path()
            bow.move(to: CGPoint(x: 0, y: r * 0.62))
            bow.addLine(to: CGPoint(x: -r * 0.38, y: r * 0.4)); bow.addLine(to: CGPoint(x: -r * 0.38, y: r * 0.84)); bow.closeSubpath()
            bow.move(to: CGPoint(x: 0, y: r * 0.62))
            bow.addLine(to: CGPoint(x: r * 0.38, y: r * 0.4)); bow.addLine(to: CGPoint(x: r * 0.38, y: r * 0.84)); bow.closeSubpath()
            g.fill(bow, with: .color(c))
            g.fill(circle(0, r * 0.62, r * 0.1), with: .color(c))
        case .candyCane:
            // a white hook with stripes in the magic's colour
            var cane = Path()
            cane.move(to: CGPoint(x: r * 0.3, y: r))
            cane.addLine(to: CGPoint(x: r * 0.3, y: -r * 0.35))
            cane.addArc(center: CGPoint(x: -r * 0.05, y: -r * 0.35), radius: r * 0.35, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
            cane.addLine(to: CGPoint(x: -r * 0.4, y: -r * 0.15))
            let w = r * 0.28
            g.stroke(cane, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .round))
            g.stroke(cane, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .butt, dash: [w * 0.55, w * 0.65]))
        case .aurora:
            // a soft curtain of polar light: a wavy band, bright in the middle, fading up and down
            var band = Path()
            let steps = 10
            for i in 0...steps {
                let x = -r + 2 * r * CGFloat(i) / CGFloat(steps)
                let y = -r * 1.1 + CGFloat(sin(Double(i) * 0.9)) * r * 0.18
                if i == 0 { band.move(to: CGPoint(x: x, y: y)) } else { band.addLine(to: CGPoint(x: x, y: y)) }
            }
            for i in stride(from: steps, through: 0, by: -1) {
                let x = -r + 2 * r * CGFloat(i) / CGFloat(steps)
                band.addLine(to: CGPoint(x: x, y: r * 0.9 + CGFloat(sin(Double(i) * 0.9 + 1)) * r * 0.15))
            }
            band.closeSubpath()
            g.fill(band, with: .linearGradient(Gradient(stops: [.init(color: c.opacity(0), location: 0),
                                                                  .init(color: c.opacity(0.55), location: 0.55),
                                                                  .init(color: c.opacity(0.2), location: 0.85),
                                                                  .init(color: c.opacity(0), location: 1)]),
                                               startPoint: CGPoint(x: 0, y: -r * 1.2), endPoint: CGPoint(x: 0, y: r * 1.05)))
        case .firefly:
            // a glowing firefly: a wide soft halo, a bright inner glow, a little light cross and a white-hot centre
            g.fill(circle(0, 0, r * 2.2), with: .radialGradient(Gradient(colors: [c.opacity(0.55), c.opacity(0.18), c.opacity(0)]),
                                                               center: .zero, startRadius: 0, endRadius: r * 2.2))
            g.fill(circle(0, 0, r * 0.8), with: .radialGradient(Gradient(colors: [.white, c, c.opacity(0)]),
                                                               center: .zero, startRadius: 0, endRadius: r * 0.8))
            var glint = Path()
            glint.move(to: CGPoint(x: -r * 1.1, y: 0)); glint.addLine(to: CGPoint(x: r * 1.1, y: 0))
            glint.move(to: CGPoint(x: 0, y: -r * 1.1)); glint.addLine(to: CGPoint(x: 0, y: r * 1.1))
            g.stroke(glint, with: .color(c.opacity(0.8)), style: StrokeStyle(lineWidth: max(1, r * 0.1), lineCap: .round))
            g.fill(circle(0, 0, r * 0.22), with: .color(.white))
        case .marshmallow:
            // a soft little cylinder, lit from the top
            let body = CGRect(x: -r * 0.6, y: -r * 0.35, width: r * 1.2, height: r * 0.9)
            g.fill(Path(roundedRect: body, cornerRadius: r * 0.3), with: .color(c))
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.6, y: -r * 0.55, width: r * 1.2, height: r * 0.45)), with: .color(.white))
            g.stroke(Path(roundedRect: body.insetBy(dx: 0, dy: -r * 0.1).offsetBy(dx: 0, dy: -r * 0.1), cornerRadius: r * 0.32),
                     with: .color(Color(hex: 0xD8BFAE)), lineWidth: max(1, r * 0.07))
        case .note:
            // an eighth note
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.62, y: r * 0.2, width: r * 0.62, height: r * 0.46))
                    .applying(CGAffineTransform(rotationAngle: -0.4)), with: .color(c))
            var stem = Path()
            stem.move(to: CGPoint(x: -r * 0.08, y: r * 0.3)); stem.addLine(to: CGPoint(x: -r * 0.08, y: -r * 0.8))
            g.stroke(stem, with: .color(c), lineWidth: max(1, r * 0.13))
            var flag = Path()
            flag.move(to: CGPoint(x: -r * 0.08, y: -r * 0.8))
            flag.addQuadCurve(to: CGPoint(x: r * 0.45, y: -r * 0.2), control: CGPoint(x: r * 0.45, y: -r * 0.55))
            g.stroke(flag, with: .color(c), style: StrokeStyle(lineWidth: max(1, r * 0.13), lineCap: .round))
        case .petal:
            // a cherry blossom petal with a little notch at the tip
            var p = Path()
            p.move(to: CGPoint(x: 0, y: r * 0.85))
            p.addCurve(to: CGPoint(x: -r * 0.18, y: -r * 0.7), control1: CGPoint(x: -r * 0.75, y: r * 0.3), control2: CGPoint(x: -r * 0.6, y: -r * 0.6))
            p.addLine(to: CGPoint(x: 0, y: -r * 0.5))
            p.addLine(to: CGPoint(x: r * 0.18, y: -r * 0.7))
            p.addCurve(to: CGPoint(x: 0, y: r * 0.85), control1: CGPoint(x: r * 0.6, y: -r * 0.6), control2: CGPoint(x: r * 0.75, y: r * 0.3))
            p.closeSubpath()
            g.fill(p, with: .color(c))
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.12, y: r * 0.25, width: r * 0.24, height: r * 0.45)), with: .color(.white.opacity(0.5)))
        case .confetti:
            g.fill(Path(roundedRect: CGRect(x: -r * 0.28, y: -r * 0.55, width: r * 0.56, height: r * 1.1), cornerRadius: r * 0.08), with: .color(c))
        case .rainbow:
            // a small rainbow: four bands over a little cloud at each foot
            let bands: [UInt32] = [0xFF6F91, 0xFFC94D, 0x5ED38F, 0x5FA8F0]
            let w = r * 0.2
            for (k, band) in bands.enumerated() {
                let rr = r - CGFloat(k) * w - w / 2
                var arc = Path()
                arc.addArc(center: CGPoint(x: 0, y: r * 0.35), radius: rr, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                g.stroke(arc, with: .color(Color(hex: band)), lineWidth: w * 1.05)
            }
            for sx in [CGFloat(-1), 1] {
                let cx = sx * (r - w * 2)
                g.fill(circle(cx - r * 0.16, r * 0.42, r * 0.2), with: .color(.white))
                g.fill(circle(cx + r * 0.14, r * 0.4, r * 0.24), with: .color(.white))
                g.fill(circle(cx, r * 0.28, r * 0.22), with: .color(.white))
            }
        case .leaf:
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -r))
            p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * 0.95, y: 0))
            p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: -r * 0.95, y: 0))
            p.closeSubpath()
            g.fill(p, with: .color(c))
            var vein = Path()
            vein.move(to: CGPoint(x: 0, y: -r * 0.8)); vein.addLine(to: CGPoint(x: 0, y: r * 1.15))
            g.stroke(vein, with: .color(.white.opacity(0.55)), lineWidth: max(0.8, r * 0.09))
        }
    }
}

/// A magic's little picture for tiles and chips: two of its particles.
/// Northern Lights: waving curtains of polar light across the whole sky behind the cat.
/// Drawn as thin vertical rays (bright at the top, fading down) under a dusky night tint. No blur, so it stays smooth.
enum AuroraSky {
    /// colour mixes for the light; each petting picks one at random, so it looks different every time
    static let palettes: [[UInt32]] = [
        [0x5EE6A8, 0x4FD6E0, 0xA07BFF],   // classic green, teal, violet
        [0xFF8AD0, 0xA07BFF, 0x6FA8FF],   // pink, violet, blue
        [0x4FE0C8, 0x5F9DFF, 0x9C7BFF],   // aqua, blue, indigo
        [0x7DFFB2, 0xE4FF7A, 0xFF9AD5],   // mint, lime, pink
        [0xC58BFF, 0xFF8FB8, 0xFFC08A],   // lilac, rose, peach
        [0x3FE0A0, 0x56D8FF, 0xF07BFF],   // emerald, cyan, magenta
    ]

    /// `strength` 0...1 fades it in and out; `time` in seconds keeps it waving.
    static func draw(in ctx: GraphicsContext, size: CGSize, time t: Double, strength: CGFloat, colors: [UInt32]) {
        guard strength > 0.01, size.width > 0, !colors.isEmpty else { return }
        let w = size.width, h = size.height
        let k = Double(strength)
        // a light dusk tint from the top, just enough for the light to show on the cream background
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(stops: [
            .init(color: Color(hex: 0x1E2A55).opacity(0.5 * k), location: 0),
            .init(color: Color(hex: 0x2A3A6E).opacity(0.28 * k), location: 0.38),
            .init(color: Color(hex: 0x2A3A6E).opacity(0), location: 0.72)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // three soft ribbons, each waving slowly on its own
        let ribbons: [(base: CGFloat, height: CGFloat, color: UInt32, speed: Double, wave: Double)] = [
            (0.08, 0.36, colors[0], 0.22, 1.3),
            (0.17, 0.30, colors[min(1, colors.count - 1)], -0.17, 1.8),
            (0.03, 0.28, colors[min(2, colors.count - 1)], 0.13, 1.0),
        ]
        // many narrow columns with gentle changes between them, so it reads as one smooth veil
        let columns = 96
        let cw = w / CGFloat(columns)
        var g = ctx
        g.blendMode = .plusLighter
        for (n, rb) in ribbons.enumerated() {
            let c = Color(hex: rb.color)
            let phase = Double(n) * 2.1
            for i in 0...columns {
                let x = CGFloat(i) * cw
                let u = Double(x / w)
                let top = h * (rb.base + 0.06 * CGFloat(sin(u * .pi * 2 * rb.wave + t * rb.speed * 2 + phase))
                               + 0.015 * CGFloat(sin(u * .pi * 5 + t * 0.5 + phase)))
                let len = h * rb.height * CGFloat(0.8 + 0.2 * sin(u * .pi * 2.5 + t * 0.35 + phase))
                // soft folds: slow, wide brightening and dimming instead of sharp rays
                let fold = 0.7 + 0.3 * sin(u * 9 + t * rb.speed * 2.5 + phase)
                let edge = min(1, min(u, 1 - u) * 5 + 0.2)
                let a = k * fold * edge * 0.42
                guard a > 0.015 else { continue }
                g.fill(Path(CGRect(x: x - cw * 0.5, y: top, width: cw, height: len)),
                       with: .linearGradient(Gradient(stops: [.init(color: c.opacity(0), location: 0),
                                                              .init(color: c.opacity(a), location: 0.25),
                                                              .init(color: c.opacity(a * 0.5), location: 0.55),
                                                              .init(color: c.opacity(0), location: 1)]),
                                             startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: top + len)))
            }
        }
    }
}

struct MagicIcon: View {
    let magic: Magic
    var side: CGFloat = 40

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            var g = ctx
            if magic.backdrop {
                // Northern Lights: a little curtain of polar light
                g.translateBy(x: s * 0.46, y: s * 0.46)
                PetSparkle.drawShape(.aurora, r: s * 0.42, color: Color(hex: magic.colors[0]), in: g)
                var v = ctx
                v.translateBy(x: s * 0.4, y: s * 0.36)
                PetSparkle.drawShape(.aurora, r: s * 0.3, color: Color(hex: magic.colors[2]), in: v)
            } else if magic.shapes[0] == .comet {
                // a shooting star flying up and to the right, its tail down to the left
                g.translateBy(x: s * 0.7, y: s * 0.32)
                g.rotate(by: .degrees(-35))
                PetSparkle.drawShape(.comet, r: s * 0.2, color: Color(hex: magic.colors[0]), in: g)
            } else {
                g.translateBy(x: s * 0.42, y: s * 0.44)
                PetSparkle.drawShape(magic.shapes[0], r: s * 0.36, color: Color(hex: magic.colors[0]), in: g)
            }
            var h = ctx
            h.translateBy(x: s * 0.8, y: s * 0.78)
            PetSparkle.drawShape(magic.shapes.last ?? magic.shapes[0], r: s * 0.17,
                                 color: Color(hex: magic.colors[min(1, magic.colors.count - 1)]), in: h)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}
