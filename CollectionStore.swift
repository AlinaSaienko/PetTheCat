import SwiftUI
import WidgetKit

// MARK: - Weighted roll

/// SplitMix64, so tests and QA can replay exact rolls with a fixed seed.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum BoxRoller {
    /// Each basic cat 71/360 (19.72%), the secret cat 5/360 (1 in 72).
    /// With `after`, that cat is left out and its share goes to the other basic cats.
    static func roll<G: RandomNumberGenerator>(_ series: Series, after last: String? = nil, using rng: inout G) -> String {
        let weights = series.nextWeights(after: last)
        let total = weights.reduce(0) { $0 + $1.weight }
        var x = Int.random(in: 0..<total, using: &rng)
        for (id, w) in weights {
            x -= w
            if x < 0 { return id }
        }
        return weights.last { $0.weight > 0 }?.id ?? series.designs[0]
    }

    /// Uses the system's secure random generator (seeded by iOS; tap timing has no influence).
    static func roll(_ series: Series, after last: String? = nil) -> String {
        var rng = SystemRandomNumberGenerator()
        return roll(series, after: last, using: &rng)
    }
}

// MARK: - Free boxes

struct FreeBoxSchedule {
    /// unopened daily boxes stack up to this many (bonus boxes may go above it)
    static let stackLimit = 3

    var calendar: Calendar = .current
    let start: DateComponents
    let end: DateComponents

    func dayKey(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private func day(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    private func day(_ c: DateComponents) -> Date? {
        calendar.date(from: DateComponents(year: c.year, month: c.month, day: c.day))
    }

    /// Is the drop window still open (or not started yet) on `now`?
    func seasonNotOver(_ now: Date) -> Bool {
        guard let last = day(end) else { return false }
        return calendar.startOfDay(for: now) <= last
    }

    /// Daily boxes earned after `lastDay` up to and including today, inside the window.
    /// Once the window has closed nothing more drops (no catch-up after Jan 6).
    /// Moving the clock back never takes boxes away and never grants any.
    func newDrops(lastDay: String?, now: Date) -> (count: Int, lastDay: String?) {
        guard let first = day(start), let last = day(end) else { return (0, lastDay) }
        let today = calendar.startOfDay(for: now)
        guard today <= last else { return (0, lastDay) }   // season over: nothing more drops
        let upTo = today
        var from = first
        if let lastDay, let prev = day(lastDay), let next = calendar.date(byAdding: .day, value: 1, to: prev) {
            from = max(from, next)
        }
        guard from <= upTo else { return (0, lastDay) }
        let n = (calendar.dateComponents([.day], from: from, to: upTo).day ?? 0) + 1
        return (n, dayKey(upTo))
    }
}

// MARK: - Box rules on the saved data (pure, so they can be unit-tested)

struct OpenedBox: Equatable {
    let id: String
    let isDuplicate: Bool
    let count: Int
    let bonusEarned: Bool
    /// copies of this cat towards its next bonus box (1…3; a bonus comes at 3, 6, 9 …)
    let duplicateProgress: Int
    /// this box was itself a bonus box
    var fromBonus = false
}

extension CollectionData {
    /// First launch of 1.1: keep the cat picked in 1.0 ("breedIndex" indexed the classic cats).
    static func upgradingFromV1(breedIndex: Int) -> CollectionData {
        var d = CollectionData()
        d.selected = Breed.classic[min(max(breedIndex, 0), Breed.classic.count - 1)].id
        d.seen = Breed.classic.map(\.id)
        return d
    }

    /// Welcome box (once, until the season ends) plus daily boxes, stacking up to the limit.
    mutating func addFreeBoxes(_ schedule: FreeBoxSchedule, now: Date) {
        if !welcomeGiven && schedule.seasonNotOver(now) {
            welcomeGiven = true
            unopened += 1
        }
        let drop = schedule.newDrops(lastDay: lastDropDay, now: now)
        if drop.count > 0 {
            unopened = max(unopened, min(FreeBoxSchedule.stackLimit, unopened + drop.count))
            lastDropDay = drop.lastDay
        }
    }

    static let copiesForBonus = 3

    /// Records an opened Glow box.
    mutating func recordGlowOpened(_ id: String) -> OpenedBox { recordPaidOpened(id, in: Catalog.glow) }

    /// Records an opened box of a paid series. Its unopened boxes are worked out from what was earned
    /// (see earned(_:)), so the bonus for a 3rd copy shows up there by itself.
    mutating func recordPaidOpened(_ id: String, in s: Series) -> OpenedBox {
        let fromBonus = takeBonusBox(s)
        setOpened(openedBoxes(s) + 1, last: id, s)
        opened += 1
        let n = (owned[id] ?? 0) + 1
        owned[id] = n
        let bonus = n % Self.copiesForBonus == 0
        let progress = bonus ? Self.copiesForBonus : n % Self.copiesForBonus
        return OpenedBox(id: id, isDuplicate: n > 1, count: n, bonusEarned: bonus, duplicateProgress: progress,
                         fromBonus: fromBonus)
    }

    /// Records an opened box. The 3rd copy of the same cat (and the 6th, 9th …) gives a bonus box.
    mutating func recordOpened(_ id: String) -> OpenedBox {
        let fromBonus = takeBonusBox(Catalog.boxSeries)
        unopened = max(0, unopened - 1)
        opened += 1
        lastOpened = id
        let n = (owned[id] ?? 0) + 1
        owned[id] = n
        let bonus = n % Self.copiesForBonus == 0
        if bonus { unopened += 1 }
        let progress = n % Self.copiesForBonus == 0 ? Self.copiesForBonus : n % Self.copiesForBonus
        return OpenedBox(id: id, isDuplicate: n > 1, count: n, bonusEarned: bonus, duplicateProgress: progress,
                         fromBonus: fromBonus)
    }
}

// MARK: - The player's collection

/// Owned cats, unopened boxes and progress. Saved as JSON in the App Group (so the widget can read it)
/// and mirrored to iCloud key-value storage, so cats survive a reinstall and appear on other devices.
@MainActor
final class CollectionStore: ObservableObject {
    static let shared = CollectionStore()

    @Published private(set) var data = CollectionData()

    let series = Catalog.boxSeries
    private let cloud = NSUbiquitousKeyValueStore.default
    private let cloudKey = "collection.v1"
    private var schedule: FreeBoxSchedule {
        FreeBoxSchedule(start: series.dropStart ?? DateComponents(), end: series.dropEnd ?? DateComponents())
    }

    private var fileURL: URL {
        if let url = SharedCollection.fileURL { return url }
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("collection.json")
    }

    private init() {
        if let d = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode(CollectionData.self, from: d) {
            data = saved
        } else {
            data = .upgradingFromV1(breedIndex: UserDefaults.standard.integer(forKey: "breedIndex"))
        }
        mergeFromCloud()
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.mergeFromCloud() }
        }
        cloud.synchronize()
    }

    // MARK: Reading

    /// free (Christmas) boxes
    var unopened: Int { data.unopened }
    var glowUnopened: Int { data.glowUnopened }
    /// boxes of every paid series waiting to be opened
    var paidUnopened: Int { Catalog.paid.reduce(0) { $0 + data.unopened($1) } }
    var totalUnopened: Int { data.unopened + paidUnopened }
    func unopened(_ s: Series) -> Int { s.paid != nil ? data.unopened(s) : data.unopened }
    func bonusWaiting(_ s: Series) -> Int { data.bonusWaiting(s) }
    /// the series whose box the gift button opens: free Christmas boxes first, then paid series in release order
    var nextBoxSeries: Series {
        if data.unopened > 0 { return series }
        return Catalog.paid.first { data.unopened($0) > 0 } ?? series
    }
    func count(_ id: String) -> Int { data.count(id) }
    func isOwned(_ id: String) -> Bool { data.isOwned(id) }
    func isNew(_ id: String) -> Bool { isOwned(id) && !data.seen.contains(id) }


    var selectedBreed: Breed { look(Catalog.splitPick(data.selected).id) }

    /// A cat as it looks right now: its newest copy, or the copy picked on its looks screen.
    func look(_ id: String) -> Breed {
        guard let b = Catalog.breed(id) else { return Breed.classic[0] }
        let n = data.currentCopy(id)
        return n > 1 ? b.copy(n) : b
    }

    /// Does this cat have more than one look to choose from (My cats opens its looks screen)?
    func hasLooks(_ id: String) -> Bool { count(id) > 1 && CopyVariants.hasVariants(id) }

    /// classic first, then boxed cats the player owns, in series order
    var ownedBreeds: [Breed] { Breed.all.filter { isOwned($0.id) } }

    /// The bottom picker: one entry per cat, in the look it has right now.
    var pickerBreeds: [Breed] { ownedBreeds.map { look($0.id) } }

    var foundInSeries: Int { series.designs.filter { isOwned($0) }.count }
    /// has the player bought a box or pass of this paid series (on any of their devices)?
    func hasBought(_ s: Series) -> Bool { !data.boxTx(s).isEmpty || !data.passBoxes(s).isEmpty }

    func found(in s: Series) -> Int { s.designs.filter { isOwned($0) }.count }

    // MARK: Free boxes

    /// Hands out the welcome box and any daily boxes earned since last time.
    func refreshFreeBoxes(now: Date = Date()) {
        var d = data
        d.addFreeBoxes(schedule, now: now)
        update(d)
    }

    /// The pop-up shows by itself at most once per day.
    func shouldShowPopupToday(now: Date = Date()) -> Bool {
        totalUnopened > 0 && data.lastPopupDay != schedule.dayKey(now)
    }

    func markPopupShown(now: Date = Date()) {
        var d = data
        d.lastPopupDay = schedule.dayKey(now)
        update(d)
    }

    typealias Opened = OpenedBox

    /// Opens one box: rolls, records the cat and handles duplicates (every 3rd one gives a bonus box).
    func openBox(_ s: Series, forcing forced: String? = nil) -> Opened? {
        guard s.paid != nil else { return openBox(forcing: forced) }
        guard data.unopened(s) > 0 else { return nil }
        let id = forced ?? BoxRoller.roll(s, after: data.lastOpened(s))
        var d = data
        let result = d.recordPaidOpened(id, in: s)
        update(d)
        return result
    }

    func openBox(forcing forced: String? = nil) -> Opened? {
        guard data.unopened > 0 else { return nil }
        let id = forced ?? BoxRoller.roll(series, after: data.lastOpened)
        var d = data
        let result = d.recordOpened(id)
        update(d)
        return result
    }

    // MARK: Paid boxes (called by Shop)

    /// Adds the box for a single-box purchase once, however often StoreKit reports it.
    @discardableResult
    func addBoughtBox(transactionID: String, series s: Series = Catalog.glow) -> Bool {
        guard !data.boxTx(s).contains(transactionID) else { return false }
        var d = data
        d.setBoxTx(data.boxTx(s) + [transactionID], s)
        update(d)
        return true
    }

    /// Pass: makes sure `count` of this subscription period's daily boxes have been added.
    func setPassBoxes(transactionID: String, count: Int, series s: Series = Catalog.glow) {
        guard count > (data.passBoxes(s)[transactionID] ?? 0) else { return }
        var d = data
        var p = data.passBoxes(s)
        p[transactionID] = count
        d.setPassBoxes(p, s)
        update(d)
    }

    func passBoxes(transactionID: String, series s: Series = Catalog.glow) -> Int { data.passBoxes(s)[transactionID] ?? 0 }

    var shopSeen: Bool { data.shopSeen ?? false }
    /// has the shop been opened since this series went on sale? (Glow Fluff counts as seen with the old flag)
    func shopSeen(_ s: Series) -> Bool {
        s.id == Catalog.glow.id ? shopSeen : (data.shopSeenSeries ?? []).contains(s.id)
    }
    func markShopSeen(_ list: [Series] = [Catalog.glow]) {
        var d = data
        d.shopSeen = true
        d.shopSeenSeries = Array(Set(d.shopSeenSeries ?? []).union(list.map(\.id))).sorted()
        update(d)
    }

    /// A random id for this player, made once and kept in iCloud with the collection.
    var playerID: String {
        if let id = data.playerID { return id }
        var d = data
        d.playerID = UUID().uuidString
        update(d)
        return d.playerID!
    }

    // MARK: Pet Magic and treats

    var treats: Int { data.treats }
    var magicData: MagicData { data.magicData }
    func ownsMagic(_ m: Magic) -> Bool { data.ownsMagic(m) }
    var ownedMagic: [Magic] { Magic.all.filter(ownsMagic) }

    /// What flies out of this cat while it is petted: the magic it wears, else (Glow Fluff) its own glow, else nothing.
    /// The magic that flies out when this cat is petted. A cat with a Cozy Corner room has none: the room already
    /// fills the screen (Alina, 2026-12-26). Its magic choice is kept, so it comes back when the room is taken off.
    func activeMagic(for b: Breed) -> Magic? {
        room(for: b.id) == nil ? chosenMagic(for: b) : nil
    }

    /// the magic this cat would have without a room
    func chosenMagic(for b: Breed) -> Magic? {
        switch magicData.worn[b.id] {
        case "none"?: return nil
        case let id?: if let m = Magic.by(id), ownsMagic(m) { return m }
        case nil: break
        }
        if let c = b.glow?.petSparkles, !c.isEmpty { return .glow(c) }
        return nil
    }

    /// the magic this cat wears, picked by the player (nil = its default)
    func wornMagicID(_ id: String) -> String? { magicData.worn[id] }

    /// Puts a magic on a cat ("none" for nothing). `cats` nil = just this one cat.
    func wear(_ magicID: String, on ids: [String]) {
        if let m = Magic.by(magicID), !ownsMagic(m) { return }
        var d = data
        var m = d.magicData
        let now = Date().timeIntervalSince1970
        for id in ids { m.worn[id] = magicID; m.wornAt[id] = now }
        d.magic = m
        update(d)
    }

    /// every cat the player has (classic and boxed), by id
    var ownedCatIDs: [String] { ownedBreeds.map(\.id) }

    /// Buys a magic with treats. False when there aren't enough.
    @discardableResult
    func buy(_ magic: Magic) -> Bool {
        guard !ownsMagic(magic), treats >= magic.price else { return false }
        var d = data
        var m = d.magicData
        m.owned = Array(Set(m.owned + [magic.id])).sorted()
        d.magic = m
        update(d)
        return true
    }

    func dailyVisit(now: Date = Date()) -> (day: Int, collected: Bool) {
        data.dailyVisit(today: schedule.dayKey(now))
    }

    /// Collects today's daily visit treats (plus the Glow Pass bonus while a pass runs). Returns how many.
    @discardableResult
    func collectDaily(passActive: Bool, now: Date = Date()) -> Int {
        let today = schedule.dayKey(now)
        let visit = data.dailyVisit(today: today)
        guard !visit.collected else { return 0 }
        let amount = Treats.streak[visit.day - 1]
        var d = data
        var m = d.magicData
        m.earned["day:" + today] = amount
        if passActive { m.earned["pass:" + today] = Treats.passPerDay }
        d.magic = m
        update(d)
        return amount + (passActive ? Treats.passPerDay : 0)
    }

    /// One more minute of purring: a treat, up to the daily cap.
    func addPetMinute(now: Date = Date()) {
        let key = "pet:" + schedule.dayKey(now)
        let have = magicData.earned[key] ?? 0
        guard have < Treats.petCapPerDay else { return }
        var d = data
        var m = d.magicData
        m.earned[key] = have + 1
        d.magic = m
        update(d)
    }

    // MARK: Cozy Corner

    var cozyData: CozyData { data.cozyData }
    func owns(_ room: CozyRoom) -> Bool { cozyData.owns(room: room) }
    func owns(_ item: CozyItem) -> Bool { cozyData.owns(item: item) }
    /// the room behind this cat on the pet screen (nil = plain background)
    /// Only parts of the Corner whose sale has started show (SaleSchedule.cozyStarted); choices of other parts are
    /// kept for when they start.
    func room(for cat: String) -> CozyRoom? { SaleSchedule.shared.cozyStarted("rooms") ? cozyData.room(for: cat) : nil }
    func cozyItem(on spot: CozySpot, for cat: String) -> CozyItem? {
        SaleSchedule.shared.cozyStarted(spot) ? cozyData.item(on: spot, for: cat) : nil
    }
    func cozyItems(for cat: String) -> [CozySpot: CozyItem] {
        cozyData.items(for: cat).filter { SaleSchedule.shared.cozyStarted($0.key) }
    }

    /// Buys a room or an item with treats. False when there aren't enough (or it is owned already).
    @discardableResult
    func buyCozy(_ id: String, price: Int) -> Bool {
        guard price > 0, !cozyData.owned.contains(id), treats >= price else { return false }
        var d = data
        var c = d.cozyData
        c.owned = Array(Set(c.owned + [id])).sorted()
        d.cozy = c
        update(d)
        return true
    }

    /// Puts a room behind one cat ("none" takes it away). Nothing else changes.
    func useRoom(_ id: String, for cat: String) {
        if let r = CozyRoom.by(id), !owns(r) { return }
        var d = data
        var c = d.cozyData
        var look = c.cats[cat] ?? CozyLook()
        look.room = id
        look.roomAt = Date().timeIntervalSince1970
        c.cats[cat] = look
        d.cozy = c
        update(d)
    }

    /// Gives other cats the same corner as this one (its room and every spot).
    func copyCorner(from cat: String, to ids: [String]) {
        var d = data
        var c = d.cozyData
        let now = Date().timeIntervalSince1970
        var look = CozyLook()
        look.room = c.room(for: cat)?.id ?? "none"; look.roomAt = now
        for s in CozySpot.allCases {
            look.placed[s.rawValue] = c.item(on: s, for: cat)?.id ?? "none"; look.placedAt[s.rawValue] = now
        }
        for id in ids { c.cats[id] = look }
        d.cozy = c
        update(d)
    }

    /// Puts an item on its spot next to one cat, or empties the spot (item nil). Nothing else changes.
    func place(_ item: CozyItem?, on spot: CozySpot, for cat: String) {
        if let item, !owns(item) { return }
        var d = data
        var c = d.cozyData
        var look = c.cats[cat] ?? CozyLook()
        look.placed[spot.rawValue] = item?.id ?? "none"
        look.placedAt[spot.rawValue] = Date().timeIntervalSince1970
        c.cats[cat] = look
        d.cozy = c
        update(d)
    }

    var petTreatsToday: Int { magicData.earned["pet:" + schedule.dayKey(Date())] ?? 0 }

    /// A bought treat pack, added once however often StoreKit reports it.
    @discardableResult
    func addTreatPack(transactionID: String, amount: Int) -> Bool {
        let key = "pack:" + transactionID
        guard magicData.earned[key] == nil else { return false }
        var d = data
        var m = d.magicData
        m.earned[key] = amount
        d.magic = m
        update(d)
        return true
    }

    // MARK: Selection

    /// Picks which copy's look a cat shows; it keeps that look until another copy of it comes.
    func pickCopy(_ id: String, _ copy: Int) {
        guard hasLooks(id), (1...count(id)).contains(copy) else { return }
        var d = data
        var m = d.copyPick ?? [:]
        m[id] = [copy, count(id)]
        d.copyPick = m
        update(d)
    }

    func select(_ id: String) {
        let id = Catalog.splitPick(id).id
        guard isOwned(id), data.selected != id else { return }
        var d = data
        d.selected = id
        update(d)
    }

    func markSeen(_ id: String) {
        guard !data.seen.contains(id) else { return }
        var d = data
        d.seen.append(id)
        update(d)
    }

    // MARK: Saving

    private func update(_ d: CollectionData) {
        guard d != data else { return }
        let ownedChanged = d.owned != data.owned || d.selected != data.selected
        data = d
        save()
        if ownedChanged { WidgetCenter.shared.reloadAllTimelines() }
    }

    private func save() {
        guard let json = try? JSONEncoder().encode(data) else { return }
        try? json.write(to: fileURL, options: .atomic)
        cloud.set(json, forKey: cloudKey)
    }

    /// Combines the iCloud copy with the local one without ever losing a cat.
    private func mergeFromCloud() {
        guard let json = cloud.data(forKey: cloudKey),
              let remote = try? JSONDecoder().decode(CollectionData.self, from: json) else { return }
        var d = data
        for (id, n) in remote.owned { d.owned[id] = max(d.owned[id] ?? 0, n) }
        d.welcomeGiven = d.welcomeGiven || remote.welcomeGiven
        if let r = remote.lastDropDay, r > (d.lastDropDay ?? "") {
            // the other device already handed out these days' boxes; take its unopened count
            d.lastDropDay = r
            d.unopened = max(d.unopened, remote.unopened)
        }
        d.duplicateProgress = max(d.duplicateProgress, remote.duplicateProgress)
        d.opened = max(d.opened, remote.opened)
        d.seen = Array(Set(d.seen).union(remote.seen)).sorted()
        // Glow Fluff: purchases only ever add up, so union / max never loses or doubles a box
        if remote.glowBoxTx != nil || d.glowBoxTx != nil {
            d.glowBoxTx = Array(Set(d.glowBoxTx ?? []).union(remote.glowBoxTx ?? [])).sorted()
        }
        if let rp = remote.passBoxes {
            var p = d.passBoxes ?? [:]
            for (k, n) in rp { p[k] = max(p[k] ?? 0, n) }
            d.passBoxes = p
        }
        if let g = remote.glowGifts { d.glowGifts = max(d.glowGifts ?? 0, g) }
        if let o = remote.glowOpened, o > (d.glowOpened ?? 0) {
            d.glowOpened = o
            d.glowLastOpened = remote.glowLastOpened
        }
        if remote.shopSeen == true { d.shopSeen = true }
        // later paid series: the same union / max, per series
        if let r = remote.paidBoxTx {
            var m = d.paidBoxTx ?? [:]
            for (k, v) in r { m[k] = Array(Set(m[k] ?? []).union(v)).sorted() }
            d.paidBoxTx = m
        }
        if let r = remote.paidPassBoxes {
            var m = d.paidPassBoxes ?? [:]
            for (k, v) in r {
                var p = m[k] ?? [:]
                for (t, n) in v { p[t] = max(p[t] ?? 0, n) }
                m[k] = p
            }
            d.paidPassBoxes = m
        }
        if let r = remote.paidGifts {
            var m = d.paidGifts ?? [:]
            for (k, v) in r { m[k] = max(m[k] ?? 0, v) }
            d.paidGifts = m
        }
        if let r = remote.paidOpened {
            var m = d.paidOpened ?? [:], l = d.paidLastOpened ?? [:]
            for (k, v) in r where v > (m[k] ?? 0) {
                m[k] = v
                l[k] = remote.paidLastOpened?[k]
            }
            d.paidOpened = m
            d.paidLastOpened = l
        }
        if let r = remote.shopSeenSeries {
            d.shopSeenSeries = Array(Set(d.shopSeenSeries ?? []).union(r)).sorted()
        }
        if let r = remote.copyPick {
            // the newer pick wins (made with more copies); a tie keeps this device's
            var m = d.copyPick ?? [:]
            for (k, v) in r where v.count == 2 && (m[k]?.count != 2 || v[1] > m[k]![1]) { m[k] = v }
            d.copyPick = m
        }
        if let r = remote.bonusOpened {
            d.bonusOpened = (d.bonusOpened ?? [:]).merging(r) { max($0, $1) }
        }
        if d.playerID == nil { d.playerID = remote.playerID }
        if let r = remote.magic { d.magic = d.magicData.merged(with: r) }
        if let r = remote.cozy { d.cozy = d.cozyData.merged(with: r) }
        update(d)
    }
}
