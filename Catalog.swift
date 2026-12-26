import SwiftUI

// MARK: - Series and odds (shared by the app and the widget)

enum Rarity { case basic, secret }

struct Series {
    let id: String
    let name: String
    /// cat ids in slot order (the secret one last)
    let designs: [String]
    let secret: String?
    let isFree: Bool
    /// free boxes drop once per local calendar day from `dropStart` to `dropEnd` (inclusive)
    let dropStart: DateComponents?
    let dropEnd: DateComponents?
    /// paid series (Glow Fluff, Wild Cubs …): products, art and colours. nil for free series.
    var paid: PaidInfo? = nil

    /// Weights out of 360: every basic cat 71, the secret cat 5 (= 1 in 72).
    func weight(_ id: String) -> Int { id == secret ? 5 : 71 }
    var totalWeight: Int { designs.reduce(0) { $0 + weight($1) } }
    var basics: [String] { designs.filter { $0 != secret } }

    func rarity(_ id: String) -> Rarity { id == secret ? .secret : .basic }

    /// "19.72%" / "1.39%"
    func percent(_ id: String) -> String {
        String(format: "%.2f%%", Double(weight(id)) / Double(totalWeight) * 100)
    }

    /// Weights for the next box, out of 1440 (= 4 × 360), when `last` was the previous cat:
    /// that cat can't come twice in a row; the secret cat keeps exactly 1 in 72 (20/1440)
    /// unless it was the previous cat itself, and the basic cats share the rest equally.
    func nextWeights(after last: String?) -> [(id: String, weight: Int)] {
        let scale = 4
        guard let last, designs.contains(last) else {
            return designs.map { ($0, weight($0) * scale) }
        }
        let total = totalWeight * scale
        if last == secret {
            let each = total / basics.count                          // 288 each
            return designs.map { ($0, $0 == secret ? 0 : each) }
        }
        let secretWeight = secret.map { weight($0) * scale } ?? 0   // 20
        let each = (total - secretWeight) / (basics.count - 1)       // 355 each
        return designs.map { ($0, $0 == last ? 0 : $0 == secret ? secretWeight : each) }
    }

    /// share of the other basic cats right after you got a basic cat ("24.65%")
    var afterRepeatPercent: String {
        let w = nextWeights(after: basics.first)
        let total = w.reduce(0) { $0 + $1.weight }
        return String(format: "%.2f%%", Double(w[1].weight) / Double(total) * 100)
    }
}

/// What a paid series sells and how its shop looks. Each paid series has its own single box and
/// its own weekly pass (7 boxes, one a day). When it goes on sale is set in the backend
/// (Supabase table series_sales, see SaleSchedule in Shop.swift), so a series can ship in a build early.
struct PaidInfo {
    /// consumable: 1 box
    let boxID: String
    /// auto-renewable weekly subscription: 7 boxes, one a day
    let passID: String
    /// "Glow" → "Glow box", "Glow Pass"
    let short: String
    /// image names in GlowArt.xcassets
    let boxArt: String
    let stackArt: String
    /// under the series name in the shop ("6 glowing cats · 1 secret")
    let tagline: String
    /// SF Symbol shown next to its cats ("sparkle")
    let mark: String
    /// button / progress gradient, left to right
    let colors: [UInt32]
    /// shop hero and pop-up background, top to bottom
    let scene: [UInt32]
    /// links and checkmarks: light mode, dark mode
    let accent: (light: UInt32, dark: UInt32)
    /// on sale when the backend has never been reached (no series is: a sale needs a start date in series_sales)
    let onSaleByDefault: Bool

    var boxName: String { "\(short) box" }
    var passName: String { "\(short) Pass" }
}

enum Catalog {
    static let classic = Series(id: "classic", name: "Classic", designs: Breed.classic.map(\.id),
                                secret: nil, isFree: true, dropStart: nil, dropEnd: nil)

    static let christmas = Series(id: "christmas", name: "Christmas Series",
                                  designs: ["gingerbread", "reindeer", "elf", "frost", "cocoa", "midnight"],
                                  secret: "midnight", isFree: true,
                                  dropStart: DateComponents(year: 2026, month: 12, day: 1),
                                  dropEnd: DateComponents(year: 2027, month: 1, day: 6))

    /// Glow Fluff: paid boxes (1 box, or the weekly Glow Pass with a box a day). See Shop.swift.
    static let glow = Series(id: "glow", name: "Glow Fluff", designs: Breed.glowFluff.map(\.id),
                             secret: "stardust", isFree: false, dropStart: nil, dropEnd: nil,
                             paid: PaidInfo(boxID: "com.alinasaienko.PetTheCat.glowbox",
                                            passID: "com.alinasaienko.PetTheCat.glowpass.weekly",
                                            short: "Glow", boxArt: "glow_box", stackArt: "glow_box_stack",
                                            tagline: "6 glowing cats · 1 secret", mark: "sparkle",
                                            colors: [0xFF8A5C, 0xF06BA8, 0xA36BFF], scene: [0xF7C3AE, 0xF29A80],
                                            accent: (0x7B3FE4, 0xC3A2FF), onSaleByDefault: false))

    /// Wild Cubs: anime big-cat babies, paid like Glow Fluff with its own box and Cubs Pass.
    static let cubs = Series(id: "cubs", name: "Wild Cubs", designs: Breed.wildCubs.map(\.id),
                             secret: "rose", isFree: false, dropStart: nil, dropEnd: nil,
                             paid: PaidInfo(boxID: "com.alinasaienko.PetTheCat.cubsbox",
                                            passID: "com.alinasaienko.PetTheCat.cubspass.weekly",
                                            short: "Cubs", boxArt: "cubs_box", stackArt: "cubs_box_stack",
                                            tagline: "6 wild cubs · 1 secret", mark: "pawprint.fill",
                                            colors: [0xF7B54A, 0xE98A3A, 0xC2603A], scene: [0xF9E3BC, 0xEDBF86],
                                            accent: (0xA8501A, 0xF4B26A), onSaleByDefault: false))

    /// the series that free boxes come from right now
    static let boxSeries = christmas

    /// every series that comes in boxes
    static let boxed: [Series] = [christmas, glow, cubs]

    /// Wild Cubs is built (code, art, products) but not released yet. While this is false it is left out
    /// of the shop, My cats and the StoreKit product list, even in Debug builds. Set to true to bring it back.
    static let cubsReleased = false

    /// paid series in release order (add new ones at the end)
    static let paid: [Series] = cubsReleased ? [glow, cubs] : [glow]

    static func series(id: String) -> Series? { boxed.first { $0.id == id } }

    static func series(of id: String) -> Series? { boxed.first { $0.designs.contains(id) } }

    /// A cat by id, or one copy of it by pick id ("cocoa#2" = the 2nd Cocoa, in its own colour).
    static func breed(_ id: String) -> Breed? {
        let (base, n) = splitPick(id)
        guard let b = Breed.all.first(where: { $0.id == base }) else { return nil }
        return n > 1 ? b.copy(n) : b
    }

    /// "cocoa#2" → ("cocoa", 2), "cocoa" → ("cocoa", 1)
    static func splitPick(_ pick: String) -> (id: String, copy: Int) {
        let parts = pick.split(separator: "#", maxSplits: 1)
        guard parts.count == 2, let n = Int(parts[1]), n > 0 else { return (pick, 1) }
        return (String(parts[0]), n)
    }

    static func isClassic(_ id: String) -> Bool { classic.designs.contains(id) }

    /// Extra comic words a cat says while it is happy (on top of "Purr", "♥" …).
    static func specialWords(_ id: String) -> [String] {
        switch id {
        case "gingerbread": return ["Crunch!", "Purr"]
        case "reindeer": return ["Glow~"]
        case "elf": return ["Jingle!"]
        case "frost": return ["Brrr", "❄︎"]
        case "cocoa": return ["Mallow!"]
        case "midnight": return ["Twinkle purr!", "✦"]
        case "peach": return ["Puff!", "Glow~"]
        case "coral": return ["Sizzle purr!", "✦"]
        case "bubblegum": return ["Pop!", "Bloop"]
        case "mint": return ["Fresh!", "Glow~"]
        case "vanilla": return ["Fluff~", "☁︎"]
        case "stardust": return ["Sparkle purr!", "✦", "Twinkle~"]
        case "tiger": return ["Rawr!", "Purr"]
        case "lion": return ["Roar~", "☀︎"]
        case "leopard": return ["Spotty purr!", "Mrrp"]
        case "puma": return ["Mrrp?", "Purr"]
        case "panther": return ["Prowl purr", "☾"]
        case "rose": return ["Rawr ♥", "Love purr!", "✦"]
        default: return []
        }
    }

    /// short name for the series card ("Midnight Star" → "Midnight")
    static func shortName(_ id: String) -> String {
        if id == "midnight" { return "Midnight" }
        if paid.contains(where: { $0.designs.contains(id) }), let name = breed(id)?.name { return String(name.split(separator: " ")[0]) }
        return breed(id)?.name ?? id
    }
}

// MARK: - What the player owns (a small JSON file the widget can read too)

struct CollectionData: Codable, Equatable {
    /// how many of each boxed cat the player has (classic cats are always owned)
    var owned: [String: Int] = [:]
    var unopened = 0
    var welcomeGiven = false
    /// the last calendar day ("yyyy-MM-dd") whose free box has been handed out
    var lastDropDay: String?
    /// unused since 1.1 build 3 (bonus boxes now come with the 3rd copy of the same cat); kept so saved data still loads
    var duplicateProgress = 0
    var selected = "blue"
    /// cats that have been petted at least once (others show a "new" dot)
    var seen: [String] = []
    var lastPopupDay: String?
    var opened = 0
    /// the cat from the last box (never the same one twice in a row)
    var lastOpened: String?

    // Glow Fluff (paid boxes). All optional so older saved data still loads, and every one of them
    // merges safely between devices (union / max), see CollectionStore.mergeFromCloud.
    /// StoreKit transaction ids of single boxes already added
    var glowBoxTx: [String]?
    /// Glow Pass: subscription transaction id → how many of its daily boxes were added (up to 7)
    var passBoxes: [String: Int]?
    /// boxes given for testing / App Review
    var glowGifts: Int?
    /// Glow boxes opened so far
    var glowOpened: Int?
    var glowLastOpened: String?
    /// the shop button shows a sparkle dot until the shop is opened once
    var shopSeen: Bool?
    /// random id sent with purchases, so the server can tie them to this player without an account
    var playerID: String?

    // Later paid series (Wild Cubs …), keyed by series id. Glow Fluff keeps its own fields above,
    // so saved data from the Glow build still loads; use the per-series accessors below for both.
    var paidBoxTx: [String: [String]]?
    var paidPassBoxes: [String: [String: Int]]?
    var paidGifts: [String: Int]?
    var paidOpened: [String: Int]?
    var paidLastOpened: [String: String]?
    /// paid series whose shop tab has been opened (the shop button shows a dot for a new one)
    var shopSeenSeries: [String]?
    /// cat id → [copy the player picked on its looks screen, how many they had then].
    /// A cat shows its newest copy's look unless the player picked another one since that copy came.
    var copyPick: [String: [Int]]?
    /// series id → how many of its bonus boxes have been opened, so a waiting bonus box can be labelled.
    /// Missing (older saves): the bonuses earned so far count as opened, because nobody knows which box was one.
    var bonusOpened: [String: Int]?
    /// Pet Magic and treats (1.3). Optional so older saved data still loads; merged key by key (see MagicData).
    var magic: MagicData?
    /// Cozy Corner: rooms and items bought with treats, the room in use and what stands where (1.4). Merged like MagicData.
    var cozy: CozyData?

    /// which copy's look a cat shows right now (1 = the original)
    func currentCopy(_ id: String) -> Int {
        let n = count(id)
        guard n > 1, CopyVariants.hasVariants(id) else { return 1 }
        if let p = copyPick?[id], p.count == 2, p[1] == n, (1...n).contains(p[0]) { return p[0] }
        return n
    }

    var glowEarned: Int { earned(Catalog.glow) }
    var glowUnopened: Int { unopened(Catalog.glow) }

    // MARK: Paid series (Glow Fluff uses its original fields)

    private static func isGlow(_ s: Series) -> Bool { s.id == Catalog.glow.id }

    func boxTx(_ s: Series) -> [String] { Self.isGlow(s) ? glowBoxTx ?? [] : paidBoxTx?[s.id] ?? [] }
    func passBoxes(_ s: Series) -> [String: Int] { Self.isGlow(s) ? passBoxes ?? [:] : paidPassBoxes?[s.id] ?? [:] }
    func gifts(_ s: Series) -> Int { Self.isGlow(s) ? glowGifts ?? 0 : paidGifts?[s.id] ?? 0 }
    func openedBoxes(_ s: Series) -> Int { Self.isGlow(s) ? glowOpened ?? 0 : paidOpened?[s.id] ?? 0 }
    func lastOpened(_ s: Series) -> String? { Self.isGlow(s) ? glowLastOpened : paidLastOpened?[s.id] }

    mutating func setBoxTx(_ v: [String], _ s: Series) {
        if Self.isGlow(s) { glowBoxTx = v } else { var m = paidBoxTx ?? [:]; m[s.id] = v; paidBoxTx = m }
    }
    mutating func setPassBoxes(_ v: [String: Int], _ s: Series) {
        if Self.isGlow(s) { passBoxes = v } else { var m = paidPassBoxes ?? [:]; m[s.id] = v; paidPassBoxes = m }
    }
    mutating func setGifts(_ v: Int, _ s: Series) {
        if Self.isGlow(s) { glowGifts = v } else { var m = paidGifts ?? [:]; m[s.id] = v; paidGifts = m }
    }
    mutating func setOpened(_ v: Int, last: String?, _ s: Series) {
        if Self.isGlow(s) {
            glowOpened = v; glowLastOpened = last
        } else {
            var m = paidOpened ?? [:]; m[s.id] = v; paidOpened = m
            var l = paidLastOpened ?? [:]; l[s.id] = last; paidLastOpened = l
        }
    }

    /// Boxes of a paid series earned: bought, from its pass, gifts, and a bonus for every 3rd copy of one of its cats
    func earned(_ s: Series) -> Int {
        let bought = boxTx(s).count
        let pass = passBoxes(s).values.reduce(0, +)
        return bought + pass + gifts(s) + bonusEarned(s)
    }
    func unopened(_ s: Series) -> Int { max(0, earned(s) - openedBoxes(s)) }

    /// Bonus boxes a series has given so far: one for every 3rd copy of the same cat
    func bonusEarned(_ s: Series) -> Int { s.designs.reduce(0) { $0 + (owned[$1] ?? 0) / 3 } }
    /// How many of the boxes waiting are bonus boxes. They are opened before the others.
    func bonusWaiting(_ s: Series) -> Int {
        let earned = bonusEarned(s)
        let waiting = s.paid != nil ? unopened(s) : unopened
        return min(waiting, max(0, earned - (bonusOpened?[s.id] ?? earned)))
    }
    /// Call before recording an opened box: takes a bonus box if one waits, and says whether it did.
    mutating func takeBonusBox(_ s: Series) -> Bool {
        let isBonus = bonusWaiting(s) > 0
        var m = bonusOpened ?? [:]
        m[s.id] = (m[s.id] ?? bonusEarned(s)) + (isBonus ? 1 : 0)
        bonusOpened = m
        return isBonus
    }

    func count(_ id: String) -> Int { Catalog.isClassic(id) ? 1 : (owned[id] ?? 0) }
    /// also takes a pick id: "cocoa#2" is owned once there are 2 Cocoas
    func isOwned(_ id: String) -> Bool {
        let p = Catalog.splitPick(id)
        return count(p.id) >= p.copy
    }
}

enum SharedCollection {
    static let appGroup = "group.com.alinasaienko.PetTheCat"

    /// nil when the App Group isn't available (then the widget shows every cat)
    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("collection.json")
    }

    /// The app's Light / Dark / System choice, shared so the widget can match it.
    static let themeKey = "themeMode"
    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    /// "light", "dark" or "system"
    static var theme: String { defaults?.string(forKey: themeKey) ?? "system" }

    static func load() -> CollectionData? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CollectionData.self, from: data)
    }
}


// MARK: - Pet Magic: what flies out of the fur while a cat is petted

/// The shapes a magic's particles can have (drawn by PetSparkle in GlowArt.swift).
enum MagicShape: String, Codable { case twinkle, speck, star, heart, snowflake, bubble, paw, leaf, rainbow, comet,
    bauble, gingerman, cookie, wreath, candyCane, aurora, firefly, marshmallow, note, petal, confetti }

/// The little sound a magic makes while it flies (synthesized in Purr.swift, quiet, at most about every 1.4 s).
enum MagicSound: String, CaseIterable { case twinkle, shimmer, bells, pop, musicBox, notes, popper, patter, rustle }

/// One magic in the shop. Bought once with treats, it works on every cat, from every series.
struct Magic: Identifiable, Equatable {
    let id: String
    let name: String
    /// in treats; 0 = everyone has it
    let price: Int
    /// shop filter: "Glow", "Wild", "Onesie", "Winter"
    let theme: String
    var rare = false
    /// each particle takes one of these at random
    let shapes: [MagicShape]
    let colors: [UInt32]
    /// how it moves, 1 = like the Glow sparkles: upward speed, sideways spread, spin, size
    var rise: CGFloat = 1
    var drift: CGFloat = 1
    var spin: Double = 1
    var size: CGFloat = 1
    /// colours in turn instead of at random (Rainbow Trail)
    var cycle = false
    /// a series' own magic shows in the shop only once that series' boxes are on sale (nil = always)
    var series: String? = nil
    /// paints the whole background while petting (Northern Lights), not just particles from the finger
    var backdrop = false

    static let themes = ["Glow", "Winter", "Party", "Spring", "Wild", "Onesie"]

    var sound: MagicSound { Magic.sounds[id] ?? .twinkle }
    private static let sounds: [String: MagicSound] = [
        "sparkle": .twinkle, "stars": .twinkle, "glow": .twinkle, "rainbow": .shimmer, "aurora": .shimmer,
        "fireflies": .shimmer, "petals": .shimmer, "snow": .shimmer,
        "hearts": .pop, "bubbles": .pop, "marshmallows": .pop,
        "baubles": .bells, "wreaths": .bells, "candycanes": .bells,
        "gingerbread": .musicBox, "notes": .notes, "confetti": .popper, "paws": .patter, "leaves": .rustle,
    ]

    // Prices are placeholders until Alina sets them.
    static let all: [Magic] = [
        // the free one: plain, smaller twinkles in soft gold and silver
        Magic(id: "sparkle", name: "Sparkle Burst", price: 0, theme: "Glow", shapes: [.twinkle, .speck, .speck],
              colors: [0xF2C14E, 0xE8B04A, 0xB8C4D6], rise: 0.85, size: 0.75),
        Magic(id: "hearts", name: "Heart Puffs", price: 60, theme: "Onesie", shapes: [.heart],
              colors: [0xF58BA8, 0xFF6FA0, 0xF7B6D2, 0xE2557E], rise: 0.8, spin: 0.4, size: 1.15, series: "onesie"),
        Magic(id: "snow", name: "Snowflakes", price: 80, theme: "Winter", shapes: [.snowflake, .snowflake, .speck],
              colors: [0x7FB8E8, 0x9ED0F5, 0xA8C8F0, 0x5FA8E0], rise: 0.55, spin: 0.7, size: 1.15),
        // shooting stars: big golden stars racing out with glowing tails
        Magic(id: "stars", name: "Star Shower", price: 120, theme: "Glow", shapes: [.comet, .comet, .comet, .twinkle],
              colors: [0xFFD36E, 0xFFB84D, 0xC9A7F5, 0xFF9EC7], rise: 1.35, drift: 1.5, spin: 0, size: 1.3),
        Magic(id: "bubbles", name: "Bubbles", price: 60, theme: "Onesie", shapes: [.bubble],
              colors: [0x6FC3DC, 0xB9A6F0, 0xF7A8C8, 0x8CD9B8], rise: 0.6, drift: 0.8, spin: 0, size: 1.35, series: "onesie"),
        Magic(id: "paws", name: "Paw Prints", price: 80, theme: "Wild", shapes: [.paw],
              colors: [0xB5562A, 0xE98A3A, 0x8A5A3B, 0xD9A21B], rise: 0.7, spin: 0.3, size: 1.15, series: "cubs"),
        Magic(id: "leaves", name: "Jungle Leaves", price: 80, theme: "Wild", shapes: [.leaf],
              colors: [0x5BAF5B, 0x8CCB5E, 0x3E8E4F, 0xC9B43A], rise: 0.75, drift: 1.2, spin: 1.6, size: 1.2, series: "cubs"),
        // little rainbow arcs with sparkles in every rainbow colour (the arcs paint their own bands)
        Magic(id: "rainbow", name: "Rainbow Trail", price: 250, theme: "Glow", rare: true, shapes: [.rainbow, .rainbow, .twinkle, .twinkle, .twinkle],
              colors: [0xFF6F91, 0xFFA94D, 0xFFCC33, 0x5ED38F, 0x4DABF7, 0x9775FA], rise: 0.8, spin: 0.25, size: 1.35, cycle: true),
        // Winter: Christmas tree toys, gingerbread, wreaths, candy canes
        Magic(id: "baubles", name: "Tree Baubles", price: 80, theme: "Winter", shapes: [.bauble, .bauble, .twinkle],
              colors: [0xE0413A, 0x2E8B57, 0xD9A21B, 0x3A7BD5, 0xB98AF2], rise: 0.8, spin: 0.35, size: 1.3),
        Magic(id: "gingerbread", name: "Gingerbread", price: 80, theme: "Winter", shapes: [.gingerman, .gingerman, .cookie],
              colors: [0xE0413A, 0x3E9E4F, 0xF7F2EA, 0xF06BA8], rise: 0.75, spin: 0.6, size: 1.4),
        Magic(id: "wreaths", name: "Christmas Wreaths", price: 100, theme: "Winter", shapes: [.wreath, .wreath, .speck],
              colors: [0xD9433F, 0xC8323C, 0xD9A21B], rise: 0.7, spin: 0.25, size: 1.45),
        Magic(id: "candycanes", name: "Candy Canes", price: 60, theme: "Winter", shapes: [.candyCane, .candyCane, .speck],
              colors: [0xE0413A, 0x3E9E4F, 0xF06BA8], rise: 0.85, spin: 1.1, size: 1.3),
        // Glow: the whole sky behind the cat fills with waving polar light while petting (see AuroraSky);
        // the finger leaves only little stars. The first colours are the light's, the stars take any.
        Magic(id: "aurora", name: "Northern Lights", price: 200, theme: "Glow", rare: true,
              shapes: [.twinkle, .twinkle, .speck],
              colors: [0x5EE6A8, 0x4FD6E0, 0xA07BFF, 0xFF8AD0, 0xFFFFFF], rise: 0.7, size: 0.9, backdrop: true),
        Magic(id: "fireflies", name: "Fireflies", price: 60, theme: "Glow", shapes: [.firefly],
              colors: [0xFFD21F, 0xB6FF3B, 0x3BFFB0, 0x5FE3FF, 0xFF9F2E], rise: 0.3, drift: 1.2, spin: 0, size: 1.3),
        Magic(id: "marshmallows", name: "Cocoa Marshmallows", price: 100, theme: "Winter", shapes: [.marshmallow, .marshmallow, .speck],
              colors: [0xFFF6EE, 0xFFD1E3, 0xF3E3D3, 0xC98A5B], rise: 0.75, spin: 0.8, size: 1.2),
        Magic(id: "notes", name: "Music Notes", price: 80, theme: "Party", shapes: [.note],
              colors: [0x9775FA, 0xF06BA8, 0x4DABF7, 0xFFA94D, 0x3FB98A], rise: 0.6, drift: 0.9, spin: 0.25, size: 1.35),
        Magic(id: "confetti", name: "Confetti", price: 80, theme: "Party", shapes: [.confetti, .confetti, .confetti, .speck],
              colors: [0xFF6B6B, 0xFFD43B, 0x4DABF7, 0x69DB7C, 0xF06BA8, 0x9775FA], rise: 1.4, drift: 1.6, spin: 2.5, size: 0.95),
        Magic(id: "petals", name: "Cherry Blossoms", price: 80, theme: "Spring", shapes: [.petal, .petal, .petal, .speck],
              colors: [0xFFB7CE, 0xFF9EBB, 0xFFC8D8, 0xF7A1C4], rise: 0.45, drift: 1.3, spin: 1.2, size: 1.15),
    ]

    static func by(_ id: String) -> Magic? { all.first { $0.id == id } }

    /// A Glow Fluff cat's own sparkles, in its own colours (what it shows with no magic picked)
    static func glow(_ colors: [UInt32]) -> Magic {
        Magic(id: "glow", name: "Own glow", price: 0, theme: "Glow", shapes: [.twinkle, .twinkle, .speck], colors: colors)
    }
}

/// Treats and magic, saved with the collection. Every field only grows or carries a time stamp,
/// so two devices merge without losing or doubling anything (see merged(with:)).
struct MagicData: Codable, Equatable {
    /// treats earned, by where they came from: "day:2026-12-20" (daily visit), "pass:…" (Glow Pass bonus),
    /// "pet:2026-12-20" (purring minutes that day), "pack:<transaction id>" (bought). Boxes and new cats
    /// are counted from the collection itself (see CollectionData.treats).
    var earned: [String: Int] = [:]
    /// magic bought
    var owned: [String] = []
    /// cat id → the magic it wears ("none" = nothing). A cat missing here shows its default:
    /// its own glow for Glow Fluff, nothing for the rest.
    var worn: [String: String] = [:]
    /// when each cat's magic was picked (seconds since 1970), so the newer pick wins between devices
    var wornAt: [String: Double] = [:]

    func merged(with r: MagicData) -> MagicData {
        var d = self
        for (k, v) in r.earned { d.earned[k] = max(d.earned[k] ?? 0, v) }
        d.owned = Array(Set(d.owned).union(r.owned)).sorted()
        for (k, v) in r.worn where (r.wornAt[k] ?? 0) > (d.wornAt[k] ?? 0) {
            d.worn[k] = v
            d.wornAt[k] = r.wornAt[k]
        }
        return d
    }
}

/// Treat amounts (placeholders until Alina sets them).
enum Treats {
    static let perBox = 5
    static let perNewCat = 20
    static let petCapPerDay = 30
    static let passPerDay = 20
    /// daily visit: day 1 … 7 of a streak, then it starts again
    static let streak = [10, 10, 15, 15, 20, 20, 50]
    /// in-app purchase packs: product id → treats
    static let packs: [(id: String, amount: Int)] = [
        ("com.alinasaienko.PetTheCat.treats120", 120),
        ("com.alinasaienko.PetTheCat.treats650", 650),
        ("com.alinasaienko.PetTheCat.treats1400", 1400),
    ]
}

extension CollectionData {
    var magicData: MagicData { magic ?? MagicData() }

    /// Treats to spend: every box opened, every boxed cat found, everything in `earned`, minus magic bought.
    var treats: Int {
        let found = Catalog.boxed.flatMap(\.designs).filter { (owned[$0] ?? 0) > 0 }.count
        let earned = magicData.earned.values.reduce(0, +)
        let spent = magicData.owned.compactMap(Magic.by).reduce(0) { $0 + $1.price } + cozyData.spent
        return max(0, opened * Treats.perBox + found * Treats.perNewCat + earned - spent)
    }

    func ownsMagic(_ m: Magic) -> Bool { m.price == 0 || magicData.owned.contains(m.id) }

    /// The daily visit on `today`: which day of the 7-day streak it is (1…7) and whether it was collected.
    /// Missing a day starts the streak again at day 1.
    func dailyVisit(today: String, calendar: Calendar = .current) -> (day: Int, collected: Bool) {
        let days = Set(magicData.earned.keys.filter { $0.hasPrefix("day:") }.map { String($0.dropFirst(4)) })
        func shift(_ key: String, _ n: Int) -> String? {
            let p = key.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3, let d = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
                  let e = calendar.date(byAdding: .day, value: n, to: d) else { return nil }
            let c = calendar.dateComponents([.year, .month, .day], from: e)
            return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        }
        // how many days in a row were collected, ending on `from`
        func run(from: String) -> Int {
            var n = 0, k: String? = from
            while let key = k, days.contains(key), n < 400 { n += 1; k = shift(key, -1) }
            return n
        }
        if days.contains(today) { return ((run(from: today) - 1) % 7 + 1, true) }
        let before = shift(today, -1).map(run(from:)) ?? 0
        return (before % 7 + 1, false)
    }
}


// MARK: - Cozy Corner: a room behind the cats, with a bed, a toy and decor, bought with treats

/// Where an item stands in the room. One item per spot.
enum CozySpot: String, CaseIterable, Codable {
    case bed, climb, toy, wall, floor
    var title: String {
        switch self { case .bed: return "Bed"; case .climb: return "Climb"; case .toy: return "Toy"; case .wall: return "Wall"; case .floor: return "Floor" }
    }
}

/// A room picture that fills the pet screen behind the cat. Every cat uses the same room.
struct CozyRoom: Identifiable, Equatable {
    let id: String
    let name: String
    /// shown under the name ("Starter", "Glow Fluff" …)
    let theme: String
    /// in treats; 0 = everyone has it
    let price: Int
    /// a series' room shows only once that series' boxes are on sale (nil = always), like series magic
    var series: String? = nil
    /// image name in Assets.xcassets
    var art: String { "room_\(id)" }
    /// the room is dark (Starry Attic): light text over it
    var dark = false

    // Prices are placeholders until Alina sets them.
    static let all: [CozyRoom] = [
        CozyRoom(id: "sunny", name: "Sunny Window", theme: "Starter", price: 0),
        CozyRoom(id: "attic", name: "Starry Attic", theme: "Glow Fluff", price: 200, series: "glow", dark: true),
        CozyRoom(id: "jungle", name: "Jungle Den", theme: "Wild Cubs", price: 200, series: "cubs"),
        CozyRoom(id: "nursery", name: "Candy Nursery", theme: "Onesie Club", price: 200, series: "onesie"),
        CozyRoom(id: "cabin", name: "Snowy Cabin", theme: "Winter", price: 150),
        CozyRoom(id: "balcony", name: "Blossom Balcony", theme: "Spring", price: 150),
    ]
    static func by(_ id: String) -> CozyRoom? { all.first { $0.id == id } }
}

/// A bed, toy or piece of decor. Bought once, it can stand in any room.
struct CozyItem: Identifiable, Equatable {
    let id: String
    let name: String
    let spot: CozySpot
    /// in treats; 0 = everyone has it
    let price: Int
    /// image name in Assets.xcassets ("cozy_donut")
    var art: String { "cozy_\(id)" }
    /// width ÷ height of the picture, so it can be laid out before it loads
    let aspect: CGFloat

    // Prices are placeholders until Alina sets them.
    static let all: [CozyItem] = [
        CozyItem(id: "donut", name: "Donut bed", spot: .bed, price: 0, aspect: 1.31),
        CozyItem(id: "basket", name: "Wicker basket", spot: .bed, price: 60, aspect: 1.41),
        CozyItem(id: "cloud", name: "Cloud bed", spot: .bed, price: 90, aspect: 1.39),
        CozyItem(id: "box", name: "Heart box", spot: .bed, price: 30, aspect: 1.38),
        // the Moon bed (cozy_moon) is out for now: the cat looked odd sitting in it (Alina, 2026-12-26)
        CozyItem(id: "strawberry", name: "Strawberry cave", spot: .bed, price: 120, aspect: 1.00),
        CozyItem(id: "teacup", name: "Teacup bed", spot: .bed, price: 100, aspect: 1.39),
        CozyItem(id: "sofa", name: "Kitty sofa", spot: .bed, price: 150, aspect: 1.37),
        CozyItem(id: "heatpad", name: "Warm pad", spot: .bed, price: 60, aspect: 1.64),
        CozyItem(id: "tree", name: "Cat tree", spot: .climb, price: 150, aspect: 0.77),
        CozyItem(id: "hammock", name: "Window hammock", spot: .climb, price: 120, aspect: 1.14),
        CozyItem(id: "tunnel", name: "Rainbow tunnel", spot: .climb, price: 80, aspect: 1.45),
        CozyItem(id: "post", name: "Scratch post", spot: .climb, price: 60, aspect: 0.74),
        CozyItem(id: "yarn", name: "Yarn ball", spot: .toy, price: 0, aspect: 1.07),
        CozyItem(id: "mouse", name: "Toy mouse", spot: .toy, price: 40, aspect: 1.54),
        CozyItem(id: "feather", name: "Feather wand", spot: .toy, price: 60, aspect: 1.08),
        CozyItem(id: "jingle", name: "Jingle ball", spot: .toy, price: 40, aspect: 1.01),
        CozyItem(id: "fish", name: "Fish plush", spot: .toy, price: 50, aspect: 1.53),
        CozyItem(id: "butterfly", name: "Butterfly wand", spot: .toy, price: 60, aspect: 1.14),
        CozyItem(id: "carrot", name: "Catnip carrot", spot: .toy, price: 50, aspect: 1.07),
        CozyItem(id: "crinkle", name: "Crinkle ball", spot: .toy, price: 30, aspect: 1.06),
        CozyItem(id: "track", name: "Ball tower", spot: .toy, price: 90, aspect: 1.27),
        CozyItem(id: "robot", name: "Wind-up mouse", spot: .toy, price: 80, aspect: 1.22),
        CozyItem(id: "springs", name: "Springs", spot: .toy, price: 30, aspect: 1.12),
        CozyItem(id: "bag", name: "Paper bag", spot: .toy, price: 30, aspect: 1.27),
        CozyItem(id: "frame", name: "Paw picture", spot: .wall, price: 40, aspect: 0.79),
        CozyItem(id: "clock", name: "Kitty clock", spot: .wall, price: 60, aspect: 0.96),
        CozyItem(id: "bunting", name: "Bunting", spot: .wall, price: 40, aspect: 2.29),
        CozyItem(id: "lights", name: "Fairy lights", spot: .wall, price: 60, aspect: 2.11),
        CozyItem(id: "shelf", name: "Bookshelf", spot: .floor, price: 80, aspect: 0.94),
        CozyItem(id: "lamp", name: "Mushroom lamp", spot: .floor, price: 60, aspect: 0.90),
        CozyItem(id: "plant", name: "Monstera", spot: .floor, price: 50, aspect: 0.98),
        CozyItem(id: "bowl", name: "Fish bowl", spot: .floor, price: 30, aspect: 1.51),
        CozyItem(id: "fountain", name: "Fountain", spot: .floor, price: 70, aspect: 1.03),
        CozyItem(id: "fishrug", name: "Fish rug", spot: .floor, price: 60, aspect: 1.39),
        CozyItem(id: "starcushion", name: "Star cushion", spot: .floor, price: 50, aspect: 1.18),
    ]
    static func by(_ id: String) -> CozyItem? { all.first { $0.id == id } }
    static func on(_ spot: CozySpot) -> [CozyItem] { all.filter { $0.spot == spot } }
}

/// One cat's corner: its room and what stands on each spot. Each choice carries a time stamp, so the newer one
/// wins between devices (see CozyData.merged(with:)).
struct CozyLook: Codable, Equatable {
    /// the room behind the cat: nil or "none" = the plain background
    var room: String?
    var roomAt: Double = 0
    /// spot → item standing there ("none" = taken out). A spot missing here is empty.
    var placed: [String: String] = [:]
    var placedAt: [String: Double] = [:]

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        room = try c.decodeIfPresent(String.self, forKey: .room)
        roomAt = try c.decodeIfPresent(Double.self, forKey: .roomAt) ?? 0
        placed = try c.decodeIfPresent([String: String].self, forKey: .placed) ?? [:]
        placedAt = try c.decodeIfPresent([String: Double].self, forKey: .placedAt) ?? [:]
    }

    func merged(with r: CozyLook) -> CozyLook {
        var d = self
        if r.roomAt > d.roomAt { d.room = r.room; d.roomAt = r.roomAt }
        for (k, v) in r.placed where (r.placedAt[k] ?? 0) > (d.placedAt[k] ?? 0) {
            d.placed[k] = v
            d.placedAt[k] = r.placedAt[k]
        }
        return d
    }
}

/// Cozy Corner, saved with the collection. Rooms and items are bought once and can be used by every cat;
/// each cat has its own room and its own things (`cats`, by cat id). Bought things only grow.
struct CozyData: Codable, Equatable {
    /// rooms and items bought (ids; rooms and items never share an id)
    var owned: [String] = []
    /// each cat's corner, by cat id. A cat that isn't here has no room and nothing around it.
    var cats: [String: CozyLook] = [:]

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        owned = try c.decodeIfPresent([String].self, forKey: .owned) ?? []
        cats = try c.decodeIfPresent([String: CozyLook].self, forKey: .cats) ?? [:]
    }

    func merged(with r: CozyData) -> CozyData {
        var d = self
        d.owned = Array(Set(d.owned).union(r.owned)).sorted()
        for (cat, look) in r.cats { d.cats[cat] = (d.cats[cat] ?? CozyLook()).merged(with: look) }
        return d
    }

    /// treats spent on rooms and items
    var spent: Int {
        owned.reduce(0) { $0 + (CozyRoom.by($1)?.price ?? CozyItem.by($1)?.price ?? 0) }
    }

    func owns(room: CozyRoom) -> Bool { room.price == 0 || owned.contains(room.id) }
    func owns(item: CozyItem) -> Bool { item.price == 0 || owned.contains(item.id) }

    /// the room behind this cat, nil = plain background
    func room(for cat: String) -> CozyRoom? {
        guard let id = cats[cat]?.room, let r = CozyRoom.by(id), owns(room: r) else { return nil }
        return r
    }

    /// what stands on a spot next to this cat (nil = nothing; only what the player put there)
    func item(on spot: CozySpot, for cat: String) -> CozyItem? {
        guard let id = cats[cat]?.placed[spot.rawValue], let i = CozyItem.by(id), i.spot == spot, owns(item: i) else { return nil }
        return i
    }

    /// everything standing around this cat, by spot
    func items(for cat: String) -> [CozySpot: CozyItem] {
        var d: [CozySpot: CozyItem] = [:]
        for s in CozySpot.allCases { d[s] = item(on: s, for: cat) }
        return d
    }

    /// the cat has a room or anything around it (the pet screen then makes room for it)
    func isSetUp(_ cat: String) -> Bool { room(for: cat) != nil || !items(for: cat).isEmpty }
    /// the player has set up any cat's corner (the store's Corner dot goes away)
    var anySetUp: Bool { !cats.isEmpty }
}

extension CollectionData {
    var cozyData: CozyData { cozy ?? CozyData() }
}
