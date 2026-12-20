// GENERATED from the Pocket Purr Christmas design canvas (200×200 artboard units).
// Outfit, pattern and box shapes are taken from the design so the app matches it.
import SwiftUI

enum PathOp {
    case m(CGFloat, CGFloat), l(CGFloat, CGFloat)
    case q(CGFloat, CGFloat, CGFloat, CGFloat)
    case c(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case z
}

enum ArtShape {
    case path([PathOp])
    case ellipse(CGFloat, CGFloat, CGFloat, CGFloat, rotation: CGFloat = 0)
    case rect(CGFloat, CGFloat, CGFloat, CGFloat, radius: CGFloat)
}

/// Where a part is drawn in the cat's layer order.
enum ArtLayer { case bodyPattern, body, paw, headPattern, face, neck, top }
/// Which part of the cat the design coordinates are pinned to (so outfits squish and lean with him).
/// `neck` follows the body (not the bobbing head), for collars and scarves.
enum ArtAnchor { case head, neck, body, pawL, pawR, box }
enum ArtClip { case head, body }

struct ArtPart {
    var layer: ArtLayer
    var anchor: ArtAnchor
    var shape: ArtShape
    var fill: UInt32? = nil
    var stroke: UInt32? = nil
    var width: CGFloat = 0
    var dash: [CGFloat]? = nil
    var opacity: Double = 1
    var clip: ArtClip? = nil
    var butt = false
    /// rare copies: the fill or stroke as a gradient across the part (see CopyRarity)
    var fillGradient: [UInt32]? = nil
    var strokeGradient: [UInt32]? = nil

    init(_ layer: ArtLayer, _ anchor: ArtAnchor, _ shape: ArtShape, fill: UInt32? = nil, stroke: UInt32? = nil,
         width: CGFloat = 0, dash: [CGFloat]? = nil, opacity: Double = 1, clip: ArtClip? = nil, butt: Bool = false) {
        self.layer = layer; self.anchor = anchor; self.shape = shape; self.fill = fill; self.stroke = stroke
        self.width = width; self.dash = dash; self.opacity = opacity; self.clip = clip; self.butt = butt
    }
}

enum OutfitArt {
    /// The outfit with a later copy's accent colour swapped in (see CopyVariants); from Uncommon
    /// the accent is a gradient.
    static func parts(_ outfit: String?, tint: CopyTint?) -> [ArtPart] {
        let list = parts(outfit)
        guard let tint, let outfit else { return list }
        if outfit == "midnight" {   // the star on the head
            guard let star = tint.star else { return list }
            return list.map { p in
                var p = p
                guard p.layer == .top else { return p }
                if p.fill == 0xFFD166 { p.fill = star }
                if p.stroke == 0xE0A82E { p.stroke = CopyVariants.mix(star, 0x000000, 0.25) }
                return p
            }
        }
        let swaps = CopyVariants.swaps(outfit, tint)
        guard !swaps.isEmpty else { return list }
        let g = tint.gradient
        func role(_ c: UInt32?, _ layer: ArtLayer) -> CopyVariants.Role? {
            guard let c else { return nil }
            return swaps.first { $0.from == c && ($0.layer == nil || $0.layer == layer) }?.role
        }
        func solid(_ r: CopyVariants.Role) -> UInt32 {
            r == .main ? g[0] : r == .dark ? CopyVariants.dark(g[0]) : CopyVariants.light(g[0])
        }
        func shades(_ r: CopyVariants.Role) -> [UInt32]? {
            guard g.count > 1, r != .light else { return nil }
            return r == .main ? g : g.map(CopyVariants.dark)
        }
        return list.map { p in
            var p = p
            if let r = role(p.fill, p.layer) { p.fill = solid(r); p.fillGradient = shades(r) }
            if let r = role(p.stroke, p.layer) { p.stroke = solid(r); p.strokeGradient = shades(r) }
            return p
        }
    }

    static func parts(_ outfit: String?) -> [ArtPart] {
        switch outfit {
        case "gingerbread": return [
            ArtPart(.body, .body, .ellipse(100, 138, 4.5, 4.5), fill: 0xE0413A),
            ArtPart(.body, .body, .ellipse(100, 151, 4.5, 4.5), fill: 0xE0413A),
            ArtPart(.body, .body, .ellipse(98.6, 136.6, 1.4, 1.4), fill: 0xFFB3AE),
            ArtPart(.body, .body, .ellipse(98.6, 149.6, 1.4, 1.4), fill: 0xFFB3AE),
            ArtPart(.paw, .pawL, .path([.m(79, 180), .q(81, 177.5, 83, 180), .q(85, 182.5, 87, 180), .q(89, 177.5, 91, 180)]), stroke: 0xFFFFFF, width: 2),
            ArtPart(.paw, .pawR, .path([.m(105, 180), .q(107, 177.5, 109, 180), .q(111, 182.5, 113, 180), .q(115, 177.5, 117, 180)]), stroke: 0xFFFFFF, width: 2),
            ArtPart(.face, .head, .path([.m(50, 104), .q(52.5, 101, 55, 104), .q(57.5, 107, 60, 104), .q(62.5, 101, 65, 104)]), stroke: 0xFFFFFF, width: 2.2),
            ArtPart(.face, .head, .path([.m(135, 104), .q(137.5, 101, 140, 104), .q(142.5, 107, 145, 104), .q(147.5, 101, 150, 104)]), stroke: 0xFFFFFF, width: 2.2),
            ArtPart(.neck, .neck, .path([.m(100, 121), .l(87, 114), .l(87, 128), .z]), fill: 0xFFFFFF, stroke: 0xD9C9B5, width: 2),
            ArtPart(.neck, .neck, .path([.m(100, 121), .l(113, 114), .l(113, 128), .z]), fill: 0xFFFFFF, stroke: 0xD9C9B5, width: 2),
            ArtPart(.neck, .neck, .ellipse(100, 121, 4, 4), fill: 0xFFFFFF, stroke: 0xD9C9B5, width: 2),
        ]
        case "reindeer": return [
            // a wide collar that sits low enough to show under the chin (its colour changes on later copies)
            ArtPart(.neck, .neck, .path([.m(66, 118), .q(100, 146, 134, 118)]), stroke: 0xC8323C, width: 11),
            ArtPart(.neck, .neck, .ellipse(100, 140, 7, 7), fill: 0xE9B949, stroke: 0xB8902A, width: 2),
            ArtPart(.neck, .neck, .path([.m(97, 142.5), .l(103, 142.5)]), stroke: 0x8A6A1E, width: 1.5),
            ArtPart(.top, .head, .path([.m(80, 42), .q(100, 30, 120, 42)]), stroke: 0x8A5A3B, width: 4),
            ArtPart(.top, .head, .path([.m(88, 37), .l(84, 14), .m(85, 23), .l(76, 17), .m(86, 30), .l(94, 22)]), stroke: 0xB9875A, width: 6),
            ArtPart(.top, .head, .path([.m(112, 37), .l(116, 14), .m(115, 23), .l(124, 17), .m(114, 30), .l(106, 22)]), stroke: 0xB9875A, width: 6),
        ]
        case "elf": return [
            ArtPart(.bodyPattern, .body, .path([.m(50, 146), .q(62, 122, 84, 128), .q(82, 156, 56, 168), .z]), fill: 0xE8964A, clip: .body),
            ArtPart(.bodyPattern, .body, .path([.m(122, 168), .q(138, 152, 150, 144), .q(152, 172, 134, 186), .z]), fill: 0x3A3438, clip: .body),
            ArtPart(.headPattern, .head, .path([.m(36, 60), .q(58, 32, 88, 42), .q(84, 70, 42, 82), .z]), fill: 0xE8964A, clip: .head),
            ArtPart(.headPattern, .head, .path([.m(114, 40), .q(150, 38, 164, 70), .q(140, 80, 116, 62), .z]), fill: 0x3A3438, clip: .head),
            ArtPart(.neck, .neck, .path([.m(112, 124), .l(120, 152), .l(130, 148), .l(122, 122), .z]), fill: 0xD9433F, stroke: 0xB0302D, width: 1.5),
            ArtPart(.neck, .neck, .path([.m(116, 138), .l(126, 135)]), stroke: 0xFFFFFF, width: 3),
            ArtPart(.neck, .neck, .path([.m(70, 116), .q(100, 134, 130, 116)]), stroke: 0xD9433F, width: 9),
            ArtPart(.neck, .neck, .path([.m(82, 121), .l(83, 129), .m(100, 124), .l(100, 132), .m(118, 121), .l(117, 129)]), stroke: 0xFFFFFF, width: 3),
            ArtPart(.top, .head, .path([.m(80, 40), .q(100, 30, 122, 38), .l(112, 2), .z]), fill: 0x3E8E4F, stroke: 0x2A5E37, width: 2.5),
            ArtPart(.top, .head, .path([.m(78, 42), .q(100, 32, 124, 40)]), stroke: 0xFFFFFF, width: 7),
            ArtPart(.top, .head, .ellipse(112, 3, 5, 5), fill: 0xE9B949, stroke: 0xB8902A, width: 2),
        ]
        case "frost": return [
            ArtPart(.face, .head, .path([.m(46, 72), .q(56, 46, 98, 39)]), stroke: 0xFFFFFF, width: 3.5, opacity: 0.8),
            ArtPart(.neck, .neck, .path([.m(80, 124), .l(74, 152), .l(86, 154), .l(90, 126), .z]), fill: 0x8FD9C0, stroke: 0x5FAE95, width: 1.5),
            ArtPart(.neck, .neck, .path([.m(76, 146), .l(86, 148)]), stroke: 0x5FAE95, width: 2),
            ArtPart(.neck, .neck, .path([.m(70, 116), .q(100, 134, 130, 116)]), stroke: 0x8FD9C0, width: 10),
            ArtPart(.neck, .neck, .path([.m(70, 116), .q(100, 134, 130, 116)]), stroke: 0x5FAE95, width: 2, dash: [3, 4], butt: true),
            ArtPart(.paw, .pawL, .ellipse(87, 182, 14, 9), fill: 0xFFFFFF, stroke: 0xC9D2E2, width: 2.5),
            ArtPart(.paw, .pawR, .ellipse(113, 182, 14, 9), fill: 0xFFFFFF, stroke: 0xC9D2E2, width: 2.5),
            ArtPart(.paw, .pawL, .path([.m(74, 177), .q(87, 170, 100, 177)]), stroke: 0x8FD9C0, width: 4.5),
            ArtPart(.paw, .pawR, .path([.m(100, 177), .q(113, 170, 126, 177)]), stroke: 0x8FD9C0, width: 4.5),
        ]
        case "cocoa": return [
            ArtPart(.body, .body, .path([.m(54, 150), .c(56, 130, 64, 118, 74, 113), .l(126, 113), .c(136, 118, 144, 130, 146, 150), .c(148, 166, 147, 176, 142, 178), .l(58, 178), .c(53, 176, 52, 166, 54, 150), .z]), fill: 0xC8323C, stroke: 0x8E1F29, width: 2.5, clip: .body),
            ArtPart(.body, .body, .path([.m(56, 152), .l(64, 146), .l(72, 152), .l(80, 146), .l(88, 152), .l(96, 146), .l(104, 152), .l(112, 146), .l(120, 152), .l(128, 146), .l(136, 152), .l(144, 147)]), stroke: 0xF3E3C8, width: 4, clip: .body),
            ArtPart(.body, .body, .ellipse(76, 166, 2.4, 2.4), fill: 0xF3E3C8),
            ArtPart(.body, .body, .ellipse(100, 168, 2.4, 2.4), fill: 0xF3E3C8),
            ArtPart(.body, .body, .ellipse(124, 166, 2.4, 2.4), fill: 0xF3E3C8),
            ArtPart(.neck, .neck, .path([.m(74, 114), .q(100, 128, 126, 114)]), stroke: 0xF3E3C8, width: 6),
        ]
        case "midnight": return [
            ArtPart(.neck, .neck, .path([.m(72, 116), .q(100, 132, 128, 116)]), stroke: 0xE9B949, width: 5),
            ArtPart(.neck, .neck, .ellipse(100, 128, 6, 6), fill: 0xFFD166, stroke: 0xC99A2E, width: 2),
            ArtPart(.neck, .neck, .path([.m(97.5, 130), .l(102.5, 130)]), stroke: 0x8A6A1E, width: 1.5),
            ArtPart(.top, .head, .path([.m(84, 40), .q(100, 33, 116, 40)]), stroke: 0xE9B949, width: 4),
            ArtPart(.top, .head, .path([.m(100, 15), .l(102.7, 22.3), .l(110.5, 22.6), .l(104.4, 27.4), .l(106.5, 34.9), .l(100, 30.6), .l(93.5, 34.9), .l(95.6, 27.4), .l(89.5, 22.6), .l(97.3, 22.3), .z]), fill: 0xFFD166, stroke: 0xE0A82E, width: 1.5),
        ]
        default: return []
        }
    }

    static let box: [ArtPart] = [
        ArtPart(.top, .box, .ellipse(100, 188, 66, 8), fill: 0x000000, opacity: 0.14),
        ArtPart(.top, .box, .rect(40, 90, 120, 92, radius: 12), fill: 0xC8323C, stroke: 0x9E2630, width: 3),
        ArtPart(.top, .box, .rect(92, 90, 16, 92, radius: 0), fill: 0xE9B949),
        ArtPart(.top, .box, .ellipse(66, 152, 9, 9), fill: 0xB12A34),
        ArtPart(.top, .box, .ellipse(56, 138, 4, 4), fill: 0xB12A34),
        ArtPart(.top, .box, .ellipse(64, 132, 4, 4), fill: 0xB12A34),
        ArtPart(.top, .box, .ellipse(73, 134, 4, 4), fill: 0xB12A34),
        ArtPart(.top, .box, .ellipse(78, 142, 3.6, 3.6), fill: 0xB12A34),
        ArtPart(.top, .box, .path([.m(44, 74), .l(52, 42), .q(54, 38, 58, 41), .l(80, 72), .z]), fill: 0xD63B45, stroke: 0x9E2630, width: 3),
        ArtPart(.top, .box, .path([.m(52, 70), .l(56, 50), .l(70, 70), .z]), fill: 0xF2A7B4),
        ArtPart(.top, .box, .path([.m(156, 74), .l(148, 42), .q(146, 38, 142, 41), .l(120, 72), .z]), fill: 0xD63B45, stroke: 0x9E2630, width: 3),
        ArtPart(.top, .box, .path([.m(148, 70), .l(144, 50), .l(130, 70), .z]), fill: 0xF2A7B4),
        ArtPart(.top, .box, .rect(32, 70, 136, 30, radius: 10), fill: 0xD63B45, stroke: 0x9E2630, width: 3),
        ArtPart(.top, .box, .rect(92, 70, 16, 30, radius: 0), fill: 0xE9B949),
        ArtPart(.top, .box, .path([.m(40, 74), .q(52, 66, 64, 73), .q(74, 66, 84, 73)]), stroke: 0xFFFFFF, width: 5, opacity: 0.85),
        ArtPart(.top, .box, .ellipse(86, 60, 15, 9, rotation: -25), fill: 0xF2C94C, stroke: 0xC99A2E, width: 2.5),
        ArtPart(.top, .box, .ellipse(114, 60, 15, 9, rotation: 25), fill: 0xF2C94C, stroke: 0xC99A2E, width: 2.5),
        ArtPart(.top, .box, .ellipse(100, 66, 7, 7), fill: 0xF2C94C, stroke: 0xC99A2E, width: 2.5),
        ArtPart(.top, .box, .path([.m(156, 100), .q(168, 104, 166, 114)]), stroke: 0xC99A2E, width: 2),
        ArtPart(.top, .box, .rect(140, 112, 54, 32, radius: 6), fill: 0xFFF8EC, stroke: 0xE9B949, width: 2),
        ArtPart(.top, .box, .ellipse(166, 117, 2, 2), fill: 0xE9B949),
    ]
}


// MARK: - Later copies of the same cat

/// A 2nd, 3rd … copy of a boxed cat: the same cat with one small accent in another colour
/// (Cocoa's sweater, Elf's hat, a cub's eyes …). Copy 1 is always the original look.
struct CopyTint: Equatable {
    /// the new accent colour
    var accent: UInt32
    /// Midnight Star: the second colour of the ear and tail gradient
    var accent2: UInt32? = nil
    /// Midnight Star: the star on the head
    var star: UInt32? = nil
    /// Wild Cubs: the eye colour, as a hue turn in degrees (no accent colour then)
    var hue: Double? = nil
    /// how rare this look is (see CopyRarity); higher tiers get gradients, sparkles and a halo
    var rarity: CopyRarity = .common
    /// the accent as a gradient, accent first: 1 colour (Common), 2 (Uncommon), 3 (Rare and up)
    var colors: [UInt32] = []
    /// Wild Cubs, Uncommon and up: the second eye gets its own colour
    var hue2: Double? = nil

    var gradient: [UInt32] { colors.isEmpty ? [accent] : colors }
}

/// Like loot in a game: the more copies of one cat, the fancier the newest one looks.
enum CopyRarity: Int, Comparable {
    /// copies 2–5: one new accent colour
    case common
    /// copies 6–10: the accent becomes a 2-colour gradient, inner ears and cheeks take a hint of it
    case uncommon
    /// copies 11–15: a 3-colour gradient
    case rare
    /// copies 16–20: plus sparkles twinkling around the cat
    case epic
    /// copy 21 and up: plus a glowing halo with stars behind the cat
    case legendary

    init(copy: Int) { self = CopyRarity(rawValue: min(4, max(0, (copy - 1) / 5))) ?? .common }

    static func < (a: CopyRarity, b: CopyRarity) -> Bool { a.rawValue < b.rawValue }

    var title: String { ["Common", "Uncommon", "Rare", "Epic", "Legendary"][rawValue] }
    /// white, green, blue, purple, orange
    var color: UInt32 { [0xB9B2AA, 0x3FB950, 0x3B8BEB, 0xA35BE8, 0xF08A24][rawValue] }
}

enum CopyVariants {
    /// Accent colours a cat's later copies can get. None of them is the cat's own colour.
    /// The order is shuffled per cat (the same on every device), then copy 2 takes the first, copy 3 the next …
    static func palette(_ id: String) -> [CopyTint] {
        func list(_ c: [UInt32]) -> [CopyTint] { c.map { CopyTint(accent: $0) } }
        switch id {
        case "cocoa":        // sweater (own: red)
            return list([0x2E8B57, 0x2B5DAB, 0x7B3FA0, 0xD9A21B, 0x1F8A8A, 0xE05A9B, 0xE87830, 0x4FA3E0, 0x3F6B2E, 0xA98BD9, 0x5A6B8C, 0x8A5A3B])
        case "gingerbread":  // belly buttons (own: red)
            return list([0x3E9E4F, 0x3A7BD5, 0xE9B949, 0x8E5BD0, 0xF06BA8, 0x2BA3A3, 0xF7F2EA, 0xF28C28, 0x7FD9B5, 0x2B4C9B, 0x9ED0F5, 0xB98AF2])
        case "reindeer":     // collar (own: red)
            return list([0x2E8B57, 0x2B6CB0, 0xD9A21B, 0x7B3FA0, 0x1F9A9A, 0xE05A9B, 0xE87830, 0xAEB6C2, 0x22356B, 0x9ED36A, 0x5FC8F0, 0xF2E3C6])
        case "elf":          // hat cone (own: green)
            return list([0xD9433F, 0x2B6CB0, 0x7B3FA0, 0xD9A21B, 0xE05A9B, 0x1F9A9A, 0xE87830, 0x2B3F7A, 0x8E3B6E, 0x4FA3E0, 0x6B4A2E, 0xA0A8B8])
        case "frost":        // scarf and shoe trim (own: mint)
            return list([0xF2A7C8, 0xB9A6F0, 0x8EC8F2, 0xF7BC94, 0xF2E08A, 0xF28B82, 0x8E9BF0, 0xD98EE0, 0xC6E88A, 0xF5C6E8, 0x7FB8E8, 0xE8A0A0])
        case "midnight":     // ear and tail gradient + star on the head (own: teal→violet, gold star). Shiny colours only.
            return [
                CopyTint(accent: 0xFF9A5C, accent2: 0xFF4FA3, star: 0xF2F6FF),
                CopyTint(accent: 0x7CF0FF, accent2: 0x3D7BFF, star: 0xFF9EC7),
                CopyTint(accent: 0xFFE066, accent2: 0xFF7A45, star: 0xA8E6FF),
                CopyTint(accent: 0xFF7EB3, accent2: 0xA36BFF, star: 0xFFF1A8),
                CopyTint(accent: 0xC6FF6B, accent2: 0x2FD5A0, star: 0xFFC2E8),
                CopyTint(accent: 0x9EF7FF, accent2: 0xFF8AF0, star: 0xFFE7A0),
                CopyTint(accent: 0xFFC2E0, accent2: 0x8FB8FF, star: 0xD8C2FF),
                CopyTint(accent: 0xFF6B6B, accent2: 0xFFC94D, star: 0xC9FFF0),
                CopyTint(accent: 0xB8A2FF, accent2: 0x5BE7FF, star: 0xFFB8A0),
                CopyTint(accent: 0x7DFFB2, accent2: 0x4D8BFF, star: 0xFFD6F0),
            ]
        // Glow Fluff and Wild Cubs: the eyes turn another colour (hue turned by this many degrees; 0 would be the original)
        case "tiger", "lion", "leopard", "puma", "panther", "rose",
             "peach", "coral", "bubblegum", "mint", "vanilla", "stardust":
            return stride(from: 30.0, through: 330.0, by: 30.0).map { CopyTint(accent: 0, hue: $0) }
        default: return []
        }
    }

    /// Does this cat get a new look on later copies? (If not, all its copies stay one cat in the picker.)
    static func hasVariants(_ id: String) -> Bool { !palette(id).isEmpty }

    /// The tint of copy `copy` (1 = the original, so nil). Every copy of a cat gets its own colour:
    /// once the palette runs out, the next round uses lighter, then deeper shades of it.
    static func tint(_ id: String, copy: Int) -> CopyTint? {
        guard var t = baseTint(id, copy: copy) else { return nil }
        let all = shuffled(palette(id), seed: id)
        let rarity = CopyRarity(copy: copy)
        t.rarity = rarity
        // later colours of the gradient come from other spots in this cat's palette (never the accent itself)
        let i = copy - 2
        func other(_ k: Int) -> CopyTint { all[(i + k) % all.count] }
        if t.hue != nil {
            if rarity >= .uncommon { t.hue2 = (t.hue ?? 0) + (other(5).hue ?? 180) * 0.5 + 15 }
        } else {
            t.colors = [t.accent]
            if rarity >= .uncommon { t.colors.append(other(3).accent) }
            if rarity >= .rare { t.colors.append(other(7).accent) }
        }
        return t
    }

    private static func baseTint(_ id: String, copy: Int) -> CopyTint? {
        let all = shuffled(palette(id), seed: id)
        guard copy > 1, !all.isEmpty else { return nil }
        let i = copy - 2
        let base = all[i % all.count]
        let round = i / all.count
        guard round > 0 else { return base }
        if let h = base.hue {
            // eye colours: the next rounds sit between the ones already used (15°, then 7.5°, 22.5° …)
            var f = 0.0, d = 0.5, r = round
            while r > 0 { if r & 1 == 1 { f += d }; d /= 2; r >>= 1 }
            return CopyTint(accent: 0, hue: h + 30 * f)
        }
        // round 1: lighter, round 2: deeper, round 3: lighter still …
        let toward: UInt32 = round % 2 == 1 ? 0xFFFFFF : 0x000000
        let t = min(0.6, 0.18 * Double((round + 1) / 2) + (round % 2 == 1 ? 0.1 : 0))
        func shade(_ c: UInt32?) -> UInt32? { c.map { mix($0, toward, t) } }
        return CopyTint(accent: mix(base.accent, toward, t), accent2: shade(base.accent2), star: shade(base.star))
    }

    // MARK: Look names ("Ruby", "Light Ocean", "Sky") shown instead of Common / Uncommon …

    /// The name of copy `copy`'s look, by its colour; nil for copy 1 (the original look) or a cat without looks.
    /// Names never repeat within one cat until a cat has more than about 60 copies.
    static func name(_ id: String, copy: Int) -> String? {
        let all = shuffled(palette(id), seed: id)
        guard copy > 1, !all.isEmpty else { return nil }
        let i = copy - 2
        let round = i / all.count
        if let eyes = eyeNames[id], let hue = tint(id, copy: copy)?.hue {
            // eye colours: named from how the turned eyes really look (measured on the eye layers)
            var k = Int((hue / 15).rounded()) % 24
            if k == 0 { k = 23 }
            let base = eyes[k - 1]
            let prefix = ["Starry", "Dreamy", "Twinkle"]
            return round < 2 ? base : "\(prefix[(round - 2) % prefix.count]) \(base)"
        }
        let base = all[i % all.count]
        guard let colour = accentNames[base.accent] else { return nil }
        // later rounds are lighter, then deeper shades of the same colours (see baseTint)
        let shade = ["Light", "Deep", "Pale", "Dark", "Misty", "Velvet"]
        return round == 0 ? colour : "\(shade[(round - 1) % shade.count]) \(colour)"
    }

    /// Names of the accent colours in the palettes above (Christmas cats; Midnight Star by its first colour).
    private static let accentNames: [UInt32: String] = [
        // greens
        0x2E8B57: "Pine", 0x3F6B2E: "Moss", 0x3E9E4F: "Clover", 0x7FD9B5: "Mint", 0x9ED36A: "Lime", 0xC6E88A: "Pistachio",
        // blues
        0x2B5DAB: "Ocean", 0x2B6CB0: "Ocean", 0x4FA3E0: "Sky", 0x3A7BD5: "Cornflower", 0x2B4C9B: "Sapphire", 0x9ED0F5: "Ice",
        0x22356B: "Navy", 0x2B3F7A: "Navy", 0x5FC8F0: "Aqua", 0x8EC8F2: "Baby Blue", 0x8E9BF0: "Periwinkle", 0x7FB8E8: "Bluebell",
        // teals
        0x1F8A8A: "Teal", 0x1F9A9A: "Teal", 0x2BA3A3: "Lagoon",
        // purples
        0x7B3FA0: "Plum", 0xA98BD9: "Lavender", 0x8E5BD0: "Violet", 0xB98AF2: "Lilac", 0xB9A6F0: "Lilac", 0xD98EE0: "Orchid", 0x8E3B6E: "Berry",
        // pinks and reds
        0xE05A9B: "Raspberry", 0xF06BA8: "Flamingo", 0xD9433F: "Ruby", 0xF2A7C8: "Rose", 0xF5C6E8: "Cotton Candy", 0xF28B82: "Coral", 0xE8A0A0: "Blush",
        // oranges and yellows
        0xD9A21B: "Honey", 0xE9B949: "Butterscotch", 0xE87830: "Tangerine", 0xF28C28: "Pumpkin", 0xF7BC94: "Peach", 0xF2E08A: "Lemon",
        // browns, greys and whites
        0x8A5A3B: "Chestnut", 0x6B4A2E: "Chestnut", 0x5A6B8C: "Slate", 0xAEB6C2: "Silver", 0xA0A8B8: "Silver", 0xF7F2EA: "Snow", 0xF2E3C6: "Cream",
        // Midnight Star (ears and tail gradient)
        0xFF9A5C: "Sunset", 0x7CF0FF: "Lagoon", 0xFFE066: "Mango", 0xFF7EB3: "Fairy", 0xC6FF6B: "Aurora",
        0x9EF7FF: "Opal", 0xFFC2E0: "Cotton Candy", 0xFF6B6B: "Phoenix", 0xB8A2FF: "Nebula", 0x7DFFB2: "Mermaid",
    ]

    /// Glow Fluff and Wild Cubs: the eye colour's name for a hue turn of 15°, 30° … 345° (index 0 = 15°).
    /// Measured on each cat's eye layer, so Puma's blue eyes turned 60° read "Violet", not what a turn of amber would give.
    /// The cat's own eye colour is left out, so a copy never shares the original's name.
    private static let eyeNames: [String: [String]] = [
        "peach": ["Amber", "Tangerine", "Honey", "Lemon", "Lime", "Apple", "Emerald", "Clover", "Jade", "Mint", "Aqua", "Lagoon", "Cornflower", "Sky", "Sapphire", "Indigo", "Violet", "Amethyst", "Orchid", "Magenta", "Raspberry", "Rose", "Ruby"],
        "coral": ["Aqua", "Lagoon", "Cornflower", "Sky", "Sapphire", "Indigo", "Violet", "Amethyst", "Orchid", "Magenta", "Raspberry", "Rose", "Ruby", "Coral", "Amber", "Tangerine", "Lemon", "Honey", "Lime", "Apple", "Emerald", "Clover", "Jade"],
        "bubblegum": ["Tangerine", "Amber", "Honey", "Lemon", "Lime", "Apple", "Clover", "Jade", "Aqua", "Mint", "Cornflower", "Lagoon", "Sapphire", "Sky", "Violet", "Indigo", "Orchid", "Amethyst", "Raspberry", "Magenta", "Ruby", "Rose", "Emerald"],
        "mint": ["Amber", "Honey", "Lemon", "Apple", "Emerald", "Clover", "Jade", "Mint", "Lagoon", "Aqua", "Cornflower", "Sky", "Indigo", "Sapphire", "Violet", "Amethyst", "Magenta", "Orchid", "Raspberry", "Rose", "Ruby", "Coral", "Lime"],
        "vanilla": ["Coral", "Amber", "Lemon", "Lime", "Apple", "Emerald", "Clover", "Jade", "Mint", "Aqua", "Sky", "Lagoon", "Sapphire", "Cornflower", "Indigo", "Violet", "Amethyst", "Orchid", "Magenta", "Raspberry", "Rose", "Ruby", "Honey"],
        "stardust": ["Raspberry", "Rose", "Coral", "Ruby", "Honey", "Tangerine", "Lemon", "Amber", "Lime", "Emerald", "Mint", "Jade", "Apple", "Clover", "Lagoon", "Aqua", "Sapphire", "Sky", "Indigo", "Cornflower", "Amethyst", "Violet", "Orchid"],
        "tiger": ["Amber", "Honey", "Lemon", "Lime", "Apple", "Clover", "Jade", "Mint", "Lagoon", "Aqua", "Cornflower", "Sky", "Indigo", "Sapphire", "Amethyst", "Violet", "Magenta", "Orchid", "Rose", "Raspberry", "Coral", "Ruby", "Emerald"],
        "lion": ["Amber", "Honey", "Lemon", "Lime", "Emerald", "Clover", "Jade", "Mint", "Lagoon", "Aqua", "Cornflower", "Sky", "Indigo", "Sapphire", "Amethyst", "Violet", "Magenta", "Orchid", "Rose", "Raspberry", "Ruby", "Coral", "Apple"],
        "leopard": ["Lime", "Apple", "Clover", "Jade", "Mint", "Aqua", "Cornflower", "Lagoon", "Indigo", "Sky", "Violet", "Sapphire", "Orchid", "Amethyst", "Raspberry", "Magenta", "Ruby", "Rose", "Tangerine", "Coral", "Lemon", "Amber", "Emerald"],
        "puma": ["Lagoon", "Cornflower", "Sapphire", "Violet", "Amethyst", "Orchid", "Magenta", "Raspberry", "Rose", "Ruby", "Coral", "Tangerine", "Honey", "Amber", "Lemon", "Lime", "Apple", "Emerald", "Clover", "Jade", "Mint", "Aqua", "Indigo"],
        "panther": ["Honey", "Lemon", "Lime", "Apple", "Clover", "Jade", "Aqua", "Mint", "Cornflower", "Lagoon", "Sapphire", "Sky", "Violet", "Indigo", "Orchid", "Amethyst", "Raspberry", "Magenta", "Ruby", "Rose", "Tangerine", "Coral", "Emerald"],
        "rose": ["Amber", "Honey", "Lemon", "Lime", "Emerald", "Clover", "Jade", "Mint", "Lagoon", "Aqua", "Cornflower", "Sky", "Indigo", "Sapphire", "Amethyst", "Violet", "Magenta", "Orchid", "Raspberry", "Rose", "Ruby", "Coral", "Apple"],
    ]

    enum Role { case main, dark, light }

    /// Which colours of an outfit a tint replaces (layer nil = any layer), and as what.
    static func swaps(_ outfit: String, _ t: CopyTint) -> [(layer: ArtLayer?, from: UInt32, role: Role)] {
        switch outfit {
        case "cocoa": return [(nil, 0xC8323C, .main), (nil, 0x8E1F29, .dark)]
        case "gingerbread": return [(nil, 0xE0413A, .main), (nil, 0xFFB3AE, .light)]
        case "reindeer": return [(.neck, 0xC8323C, .main)]
        case "elf": return [(.top, 0x3E8E4F, .main), (.top, 0x2A5E37, .dark)]
        case "frost": return [(nil, 0x8FD9C0, .main), (nil, 0x5FAE95, .dark)]
        default: return []
        }
    }

    static func dark(_ c: UInt32) -> UInt32 { mix(c, 0x000000, 0.3) }
    static func light(_ c: UInt32) -> UInt32 { mix(c, 0xFFFFFF, 0.6) }

    static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        func ch(_ c: UInt32, _ s: UInt32) -> Double { Double((c >> s) & 0xFF) }
        func m(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
        return m(16) | m(8) | m(0)
    }

    /// The same "random" order on every device and every launch: seeded by the cat's id.
    private static func shuffled<T>(_ list: [T], seed: String) -> [T] {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325   // FNV-1a
        for b in seed.utf8 { h = (h ^ UInt64(b)) &* 0x0000_0100_0000_01B3 }
        var out = list
        guard out.count > 1 else { return out }
        for i in stride(from: out.count - 1, to: 0, by: -1) {
            h = h &* 6364136223846793005 &+ 1442695040888963407
            let j = Int((h >> 33) % UInt64(i + 1))
            out.swapAt(i, j)
        }
        return out
    }
}
