import XCTest
@testable import PetTheCat

// MARK: - Helpers

func calendar(_ tz: String = "Europe/Madrid") -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: tz)!
    return c
}

func christmasSchedule(_ tz: String = "Europe/Madrid") -> FreeBoxSchedule {
    FreeBoxSchedule(calendar: calendar(tz), start: Catalog.christmas.dropStart!, end: Catalog.christmas.dropEnd!)
}

func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, tz: String = "Europe/Madrid") -> Date {
    calendar(tz).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

// MARK: - Odds

final class BoxRollerTests: XCTestCase {
    let series = Catalog.christmas

    func testWeightsMatchPublishedOdds() {
        XCTAssertEqual(series.totalWeight, 360)
        XCTAssertEqual(series.basics.count, 5)
        for id in series.basics {
            XCTAssertEqual(series.weight(id), 71)
            XCTAssertEqual(series.percent(id), "19.72%")
        }
        XCTAssertEqual(series.secret, "midnight")
        XCTAssertEqual(series.weight("midnight"), 5)          // 5 / 360 = 1 in 72
        XCTAssertEqual(series.percent("midnight"), "1.39%")
    }

    func testEveryDesignExistsAsACat() {
        for id in series.designs { XCTAssertNotNil(Catalog.breed(id), id) }
        for id in Catalog.glow.designs { XCTAssertNotNil(Catalog.breed(id)?.glow, id) }
        for id in Catalog.cubs.designs { XCTAssertNotNil(Catalog.breed(id)?.glow, id) }
        // classic cats are everyone's, never boxed, even though they are painted now
        for b in Breed.classic { XCTAssertFalse(b.isBoxed, b.id); XCTAssertEqual(b.glow?.prefix, "paint") }
        for b in Breed.christmas { XCTAssertTrue(b.isBoxed, b.id); XCTAssertNotNil(b.glow?.accent, b.id) }
        XCTAssertEqual(Breed.all.count, 24)
        XCTAssertEqual(Set(Breed.all.map(\.id)).count, 24, "ids must be unique")
    }

    /// Every cat is drawn from layers (Glow Fluff, Wild Cubs, and since 1.4 the painted classic and Christmas cats):
    /// every one must be in the app.
    func testEveryPaintedLayerIsInTheApp() {
        let face = ["body", "tail", "eyes", "mouth", "purr", "meow", "shush_eyes", "shush_mouth"]
        let steps = ["half_lids", "half_eyes", "almost_lids", "almost_eyes", "meowstart", "shhstart_eyes", "shhstart_mouth"]
        for b in Breed.all {
            let look = b.glow!
            for part in face + (look.halo ? ["glow"] : []) + (look.accent != nil ? ["accent", "tail_accent"] : [])
                + (look.steps ? steps : []) {
                let name = "\(look.prefix)_\(look.asset)_\(part)"
                XCTAssertNotNil(UIImage(named: name, in: Bundle(for: CollectionStore.self), with: nil), name)
            }
        }
    }

    /// 1 million seeded rolls land within 0.1 percentage points of the published odds.
    func testMillionRollsMatchOdds() {
        var rng = SeededGenerator(seed: 2026)
        let n = 1_000_000
        var counts: [String: Int] = [:]
        for _ in 0..<n { counts[BoxRoller.roll(series, using: &rng), default: 0] += 1 }
        for id in series.designs {
            let expected = Double(series.weight(id)) / Double(series.totalWeight) * 100
            let actual = Double(counts[id] ?? 0) / Double(n) * 100
            XCTAssertEqual(actual, expected, accuracy: 0.1, "\(id): \(actual)% vs \(expected)%")
        }
    }

    func testNextWeightsAfterABasicCat() {
        let w = Dictionary(uniqueKeysWithValues: series.nextWeights(after: "elf").map { ($0.id, $0.weight) })
        XCTAssertEqual(w.values.reduce(0, +), 1440)
        XCTAssertEqual(w["elf"], 0)
        XCTAssertEqual(w["midnight"], 20, "secret stays 1 in 72")
        for id in series.basics where id != "elf" { XCTAssertEqual(w[id], 355) }
        XCTAssertEqual(series.afterRepeatPercent, "24.65%")
    }

    func testNextWeightsAfterTheSecretCat() {
        let w = Dictionary(uniqueKeysWithValues: series.nextWeights(after: "midnight").map { ($0.id, $0.weight) })
        XCTAssertEqual(w.values.reduce(0, +), 1440)
        XCTAssertEqual(w["midnight"], 0)
        for id in series.basics { XCTAssertEqual(w[id], 288) }
    }

    func testNoWeightChangeWithoutAPreviousCat() {
        let w = Dictionary(uniqueKeysWithValues: series.nextWeights(after: nil).map { ($0.id, $0.weight) })
        XCTAssertEqual(w["midnight"], 20)
        XCTAssertEqual(w["gingerbread"], 284)           // 71/360 = 284/1440
    }

    /// 200k chained boxes: never the same cat twice in a row, secret still 1 in 72,
    /// and over a long run each basic cat still comes up about equally often.
    func testNeverTheSameCatTwiceInARow() {
        var rng = SeededGenerator(seed: 7)
        let n = 200_000
        var last: String?
        var counts: [String: Int] = [:]
        for _ in 0..<n {
            let id = BoxRoller.roll(series, after: last, using: &rng)
            XCTAssertNotEqual(id, last)
            counts[id, default: 0] += 1
            last = id
        }
        let secretShare = Double(counts["midnight"] ?? 0) / Double(n) * 100
        XCTAssertEqual(secretShare, 100.0 / 72, accuracy: 0.1)
        for id in series.basics {
            XCTAssertEqual(Double(counts[id] ?? 0) / Double(n) * 100, (100 - 100.0 / 72) / 5, accuracy: 0.3, id)
        }
    }

    func testSameSeedGivesSameRolls() {
        var a = SeededGenerator(seed: 42), b = SeededGenerator(seed: 42)
        let first = (0..<50).map { _ in BoxRoller.roll(series, using: &a) }
        let second = (0..<50).map { _ in BoxRoller.roll(series, using: &b) }
        XCTAssertEqual(first, second)
    }
}

// MARK: - Free-box schedule

final class FreeBoxScheduleTests: XCTestCase {
    func schedule(_ tz: String = "Europe/Madrid") -> FreeBoxSchedule { christmasSchedule(tz) }

    func testNothingBeforeTheSeason() {
        let r = schedule().newDrops(lastDay: nil, now: date(2026, 11, 30))
        XCTAssertEqual(r.count, 0)
        XCTAssertNil(r.lastDay)
    }

    func testFirstDay() {
        let r = schedule().newDrops(lastDay: nil, now: date(2026, 12, 1, 0, 1))
        XCTAssertEqual(r.count, 1)
        XCTAssertEqual(r.lastDay, "2026-12-01")
    }

    func testSameDayGivesNothingTwice() {
        let r = schedule().newDrops(lastDay: "2026-12-05", now: date(2026, 12, 5, 23, 59))
        XCTAssertEqual(r.count, 0)
        XCTAssertEqual(r.lastDay, "2026-12-05")
    }

    func testMidnightRollover() {
        let s = schedule()
        XCTAssertEqual(s.newDrops(lastDay: "2026-12-05", now: date(2026, 12, 5, 23, 59)).count, 0)
        XCTAssertEqual(s.newDrops(lastDay: "2026-12-05", now: date(2026, 12, 6, 0, 0)).count, 1)
    }

    func testMissedDaysAreCounted() {
        // last box Dec 3, back on Dec 8 → Dec 4…8 = 5 days (the stack limit is applied by the collection)
        let r = schedule().newDrops(lastDay: "2026-12-03", now: date(2026, 12, 8))
        XCTAssertEqual(r.count, 5)
        XCTAssertEqual(r.lastDay, "2026-12-08")
    }

    func testLateInstallStillGetsBoxesSinceDecemberFirst() {
        let r = schedule().newDrops(lastDay: nil, now: date(2026, 12, 9))
        XCTAssertEqual(r.count, 9)
    }

    func testClockMovedBackGivesNothingAndKeepsProgress() {
        let r = schedule().newDrops(lastDay: "2026-12-10", now: date(2026, 12, 7))
        XCTAssertEqual(r.count, 0)
        XCTAssertEqual(r.lastDay, "2026-12-10")
    }

    func testNothingDropsAfterTheSeasonEnds() {
        // also covers the clock being moved past Jan 6, and a first launch in February
        let r = schedule().newDrops(lastDay: "2027-01-04", now: date(2027, 3, 1))
        XCTAssertEqual(r.count, 0)
        XCTAssertEqual(r.lastDay, "2027-01-04")
        XCTAssertEqual(schedule().newDrops(lastDay: nil, now: date(2027, 2, 1)).count, 0)
    }

    func testCatchUpInsideTheSeasonStopsAtToday() {
        let r = schedule().newDrops(lastDay: "2027-01-02", now: date(2027, 1, 6, 8, 0))
        XCTAssertEqual(r.count, 4)                      // Jan 3…6
        XCTAssertEqual(r.lastDay, "2027-01-06")
    }

    func testJanuarySixthIsLastDay() {
        let s = schedule()
        XCTAssertEqual(s.newDrops(lastDay: "2027-01-05", now: date(2027, 1, 6, 23, 0)).count, 1)
        XCTAssertEqual(s.newDrops(lastDay: "2027-01-06", now: date(2027, 1, 7, 9, 0)).count, 0)
        XCTAssertTrue(s.seasonNotOver(date(2027, 1, 6, 23, 59)))
        XCTAssertFalse(s.seasonNotOver(date(2027, 1, 7, 0, 1)))
    }

    func testDaysFollowTheLocalTimeZone() {
        // 23:30 on Nov 30 in Los Angeles is already Dec 1 in Madrid
        let instant = date(2026, 11, 30, 23, 30, tz: "America/Los_Angeles")
        XCTAssertEqual(schedule("America/Los_Angeles").newDrops(lastDay: nil, now: instant).count, 0)
        XCTAssertEqual(schedule("Europe/Madrid").newDrops(lastDay: nil, now: instant).count, 1)
    }
}

// MARK: - Collection rules

final class CollectionRulesTests: XCTestCase {
    let s = christmasSchedule()

    func testWelcomeBoxOnceBeforeTheSeason() {
        var d = CollectionData()
        d.addFreeBoxes(s, now: date(2026, 11, 26))
        XCTAssertEqual(d.unopened, 1)
        d.addFreeBoxes(s, now: date(2026, 11, 27))
        XCTAssertEqual(d.unopened, 1, "welcome box is given only once")
    }

    func testNoWelcomeBoxAfterTheSeason() {
        var d = CollectionData()
        d.addFreeBoxes(s, now: date(2027, 2, 1))
        XCTAssertEqual(d.unopened, 0)
    }

    func testUnopenedBoxesStackUpToThree() {
        var d = CollectionData()
        d.welcomeGiven = true
        d.addFreeBoxes(s, now: date(2026, 12, 9))     // 9 days owed
        XCTAssertEqual(d.unopened, FreeBoxSchedule.stackLimit)
        XCTAssertEqual(d.lastDropDay, "2026-12-09")
        d.addFreeBoxes(s, now: date(2026, 12, 10))
        XCTAssertEqual(d.unopened, 3, "a full stack doesn't grow")
    }

    func testBonusBoxesAboveTheLimitAreKept() {
        var d = CollectionData()
        d.welcomeGiven = true
        d.unopened = 4
        d.lastDropDay = "2026-12-09"
        d.addFreeBoxes(s, now: date(2026, 12, 10))
        XCTAssertEqual(d.unopened, 4)
    }

    func testThirdCopyOfTheSameCatGivesABonusBox() {
        var d = CollectionData()
        d.unopened = 20
        XCTAssertFalse(d.recordOpened("elf").isDuplicate)
        var r = d.recordOpened("elf")
        XCTAssertTrue(r.isDuplicate)
        XCTAssertFalse(r.bonusEarned)
        XCTAssertEqual(r.duplicateProgress, 2)
        r = d.recordOpened("frost")
        XCTAssertFalse(r.bonusEarned)
        r = d.recordOpened("frost")
        XCTAssertFalse(r.bonusEarned, "duplicates of different cats don't add up")
        let before = d.unopened
        r = d.recordOpened("elf")                       // 3rd Elf
        XCTAssertTrue(r.bonusEarned)
        XCTAssertEqual(r.count, 3)
        XCTAssertEqual(r.duplicateProgress, 3)
        XCTAssertEqual(d.unopened, before)              // one spent, one bonus
        XCTAssertFalse(d.recordOpened("elf").bonusEarned)   // 4th
        XCTAssertFalse(d.recordOpened("elf").bonusEarned)   // 5th
        XCTAssertTrue(d.recordOpened("elf").bonusEarned)    // 6th
        XCTAssertEqual(d.count("elf"), 6)
        XCTAssertEqual(d.opened, 8)
        XCTAssertEqual(d.lastOpened, "elf")
    }

    func testClassicCatsAreAlwaysOwned() {
        let d = CollectionData()
        for b in Breed.classic { XCTAssertTrue(d.isOwned(b.id)) }
        for id in Catalog.christmas.designs { XCTAssertFalse(d.isOwned(id)) }
    }

    func testBonusBoxIsLabelledOnceForFreeAndPaidBoxes() {
        var d = CollectionData()
        d.unopened = 4
        for _ in 0..<2 { XCTAssertFalse(d.recordOpened("elf").fromBonus) }
        XCTAssertEqual(d.bonusWaiting(Catalog.boxSeries), 0, "saved daily boxes are not bonus boxes")
        XCTAssertFalse(d.recordOpened("elf").fromBonus)     // the 3rd Elf earns one
        XCTAssertEqual(d.bonusWaiting(Catalog.boxSeries), 1)
        XCTAssertEqual(d.unopened, 2)
        XCTAssertTrue(d.recordOpened("cocoa").fromBonus)
        XCTAssertFalse(d.recordOpened("frost").fromBonus, "the box left is a daily one")

        var g = CollectionData()
        g.glowBoxTx = ["1", "2", "3"]
        for _ in 0..<3 { XCTAssertFalse(g.recordGlowOpened("peach").fromBonus) }
        XCTAssertEqual(g.bonusWaiting(Catalog.glow), 1)
        XCTAssertTrue(g.recordGlowOpened("mint").fromBonus)
        XCTAssertEqual(g.bonusWaiting(Catalog.glow), 0)
    }

    func testOldSavesDoNotGuessBonusBoxes() {
        var d = CollectionData()
        d.owned = ["elf": 3]
        d.unopened = 2
        XCTAssertEqual(d.bonusWaiting(Catalog.boxSeries), 0)
        XCTAssertFalse(d.recordOpened("cocoa").fromBonus)
    }

    func testUpgradeFromV1KeepsSelectedCat() {
        for (i, b) in Breed.classic.enumerated() {
            let d = CollectionData.upgradingFromV1(breedIndex: i)
            XCTAssertEqual(d.selected, b.id)
            XCTAssertEqual(d.unopened, 0)
        }
        XCTAssertEqual(CollectionData.upgradingFromV1(breedIndex: 99).selected, Breed.classic.last!.id)
        XCTAssertTrue(CollectionData.upgradingFromV1(breedIndex: 0).seen.contains("ginger"), "classic cats show no 'new' dot")
    }

    func testSavedDataRoundTrips() throws {
        var d = CollectionData()
        d.owned = ["elf": 2, "midnight": 1]
        d.unopened = 2
        d.lastDropDay = "2026-12-12"
        let back = try JSONDecoder().decode(CollectionData.self, from: JSONEncoder().encode(d))
        XCTAssertEqual(back, d)
    }

    // MARK: Glow Fluff (paid boxes)

    func testGlowBoxesAddUpAndOpen() {
        var d = CollectionData()
        XCTAssertEqual(d.glowUnopened, 0)
        d.glowBoxTx = ["1001", "1002"]
        d.passBoxes = ["2001": 3]
        XCTAssertEqual(d.glowUnopened, 5)
        XCTAssertEqual(d.unopened, 0, "Glow boxes never mix with free Christmas boxes")
        _ = d.recordGlowOpened("peach")
        _ = d.recordGlowOpened("peach")
        let third = d.recordGlowOpened("peach")
        XCTAssertTrue(third.bonusEarned)
        XCTAssertEqual(d.glowOpened, 3)
        XCTAssertEqual(d.glowUnopened, 5 - 3 + 1, "3rd copy of a Glow cat adds a Glow box")
    }

    func testOldSavedDataStillLoadsWithGlowFields() throws {
        let old = #"{"owned":{"elf":1},"unopened":1,"welcomeGiven":true,"duplicateProgress":0,"selected":"blue","seen":[],"opened":1}"#
        let d = try JSONDecoder().decode(CollectionData.self, from: Data(old.utf8))
        XCTAssertEqual(d.glowUnopened, 0)
        XCTAssertNil(d.playerID)
    }

    func testGlowOddsMatchChristmas() {
        let g = Catalog.glow
        XCTAssertEqual(g.secret, "stardust")
        XCTAssertEqual(g.percent("peach"), "19.72%")
        XCTAssertEqual(g.percent("stardust"), "1.39%")
        XCTAssertEqual(Catalog.series(of: "mint")?.id, "glow")
    }

    // MARK: Wild Cubs (second paid series) and sale dates

    func testCubsBoxesAreSeparateFromGlow() {
        var d = CollectionData()
        let cubs = Catalog.cubs
        d.setBoxTx(["3001"], cubs)
        d.setPassBoxes(["4001": 2], cubs)
        XCTAssertEqual(d.unopened(cubs), 3)
        XCTAssertEqual(d.glowUnopened, 0, "Cubs boxes never count as Glow boxes")
        d.glowBoxTx = ["1001"]
        XCTAssertEqual(d.unopened(cubs), 3)
        XCTAssertEqual(d.glowUnopened, 1)
        _ = d.recordPaidOpened("tiger", in: cubs)
        _ = d.recordPaidOpened("tiger", in: cubs)
        let third = d.recordPaidOpened("tiger", in: cubs)
        XCTAssertTrue(third.bonusEarned)
        XCTAssertEqual(d.unopened(cubs), 3 - 3 + 1, "3rd copy of a cub adds a Cubs box")
        XCTAssertEqual(d.lastOpened(cubs), "tiger")
        XCTAssertEqual(d.glowUnopened, 1)
        XCTAssertNil(d.glowLastOpened)
    }

    func testGlowAccessorsUseTheOriginalFields() {
        var d = CollectionData()
        d.setBoxTx(["1001"], Catalog.glow)
        XCTAssertEqual(d.glowBoxTx, ["1001"])
        XCTAssertNil(d.paidBoxTx)
    }

    func testCubsCatalog() {
        let c = Catalog.cubs
        XCTAssertEqual(c.designs, ["tiger", "lion", "leopard", "puma", "panther", "rose"])
        XCTAssertEqual(c.secret, "rose")
        XCTAssertEqual(c.percent("tiger"), "19.72%")
        XCTAssertEqual(c.percent("rose"), "1.39%")
        XCTAssertEqual(Catalog.series(of: "puma")?.id, "cubs")
        XCTAssertEqual(Catalog.breed("rose")?.name, "Rosé")
        XCTAssertEqual(c.paid?.passName, "Cubs Pass")
        XCTAssertEqual(Set(Breed.all.map(\.id)).count, Breed.all.count, "cat ids are unique")
    }

    func testSaleWindows() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let open = SaleWindow(seriesID: "cubs", startsAt: now.addingTimeInterval(-60), endsAt: nil)
        let later = SaleWindow(seriesID: "cubs", startsAt: now.addingTimeInterval(60), endsAt: nil)
        let ended = SaleWindow(seriesID: "cubs", startsAt: now.addingTimeInterval(-120), endsAt: now.addingTimeInterval(-60))
        let unset = SaleWindow(seriesID: "cubs", startsAt: nil, endsAt: nil)
        XCTAssertTrue(open.isOpen(at: now))
        XCTAssertFalse(later.isOpen(at: now))
        XCTAssertFalse(ended.isOpen(at: now))
        XCTAssertFalse(unset.isOpen(at: now))
        // never reached the backend: Glow is on sale, Cubs isn't
        XCTAssertFalse(SaleSchedule.isOnSale(Catalog.glow, windows: nil, now: now))
        XCTAssertFalse(SaleSchedule.isOnSale(Catalog.cubs, windows: nil, now: now))
        // the backend answered: only rows with an open window are on sale
        XCTAssertFalse(SaleSchedule.isOnSale(Catalog.glow, windows: ["cubs": open], now: now))
        XCTAssertTrue(SaleSchedule.isOnSale(Catalog.cubs, windows: ["cubs": open], now: now))
    }

    func testSaleRowsDecode() {
        let json = #"[{"series_id":"glow","starts_at":"2026-12-01T00:00:00+00:00","ends_at":null},{"series_id":"cubs","starts_at":"2027-01-07T09:30:00.123+00:00","ends_at":null},{"series_id":"onesie","starts_at":null,"ends_at":null}]"#
        let rows = SaleWindow.decodeRows(Data(json.utf8))
        XCTAssertEqual(rows?.count, 3)
        XCTAssertNotNil(rows?[0].startsAt)
        XCTAssertNotNil(rows?[1].startsAt)
        XCTAssertNil(rows?[2].startsAt)
    }
}

// MARK: - Later copies of the same cat

final class CopyVariantTests: XCTestCase {
    func testCopiesNeverRepeatTheOriginalOrEachOther() {
        for id in Catalog.christmas.designs + Catalog.cubs.designs + Catalog.glow.designs {
            XCTAssertTrue(CopyVariants.hasVariants(id), id)
            XCTAssertNil(CopyVariants.tint(id, copy: 1), id)
            var seen: Set<String> = []
            for n in 2...40 {
                let t = CopyVariants.tint(id, copy: n)!
                XCTAssertTrue(seen.insert("\(t.accent)-\(t.accent2 ?? 0)-\(t.star ?? 0)-\(t.hue ?? 0)").inserted, "\(id) copy \(n)")
                if let h = t.hue { XCTAssertNotEqual(h.truncatingRemainder(dividingBy: 360), 0, id) }
            }
        }
        // never the cat's own colour
        XCTAssertFalse((2...20).contains { CopyVariants.tint("cocoa", copy: $0)?.accent == 0xC8323C })
        XCTAssertFalse((2...20).contains { CopyVariants.tint("elf", copy: $0)?.accent == 0x3E8E4F })
        XCTAssertFalse((2...20).contains { CopyVariants.tint("frost", copy: $0)?.accent == 0x8FD9C0 })
    }

    func testTintIsTheSameEveryTime() {
        XCTAssertEqual(CopyVariants.tint("cocoa", copy: 2), CopyVariants.tint("cocoa", copy: 2))
        XCTAssertEqual(Catalog.breed("cocoa")?.copy(3).tint, CopyVariants.tint("cocoa", copy: 3))
    }

    func testNewestCopyShowsUntilThePlayerPicksAnother() {
        var d = CollectionData()
        d.owned["cocoa"] = 3
        XCTAssertEqual(d.currentCopy("cocoa"), 3)        // the newest look by default
        d.copyPick = ["cocoa": [1, 3]]
        XCTAssertEqual(d.currentCopy("cocoa"), 1)        // picked on the looks screen
        d.owned["cocoa"] = 4
        XCTAssertEqual(d.currentCopy("cocoa"), 4)        // a new copy came: its look shows
        d.owned["blue"] = 3
        XCTAssertEqual(d.currentCopy("blue"), 1)         // classic cats have one look
    }

    func testTreatsAddUpAndMagicCostsThem() {
        var d = CollectionData()
        XCTAssertEqual(d.treats, 0)
        d.opened = 3                                   // 3 boxes
        d.owned = ["elf": 2, "peach": 1]               // 2 cats found
        XCTAssertEqual(d.treats, 3 * Treats.perBox + 2 * Treats.perNewCat)
        var m = MagicData()
        m.earned["day:2026-12-20"] = 10
        m.owned = ["hearts"]
        d.magic = m
        XCTAssertEqual(d.treats, 3 * Treats.perBox + 2 * Treats.perNewCat + 10 - Magic.by("hearts")!.price)
        XCTAssertTrue(d.ownsMagic(Magic.by("sparkle")!))   // free for everyone
        XCTAssertFalse(d.ownsMagic(Magic.by("snow")!))
    }

    func testDailyVisitStreak() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        var d = CollectionData()
        XCTAssertEqual(d.dailyVisit(today: "2026-12-20", calendar: cal).day, 1)
        var m = MagicData()
        for day in ["2026-12-18", "2026-12-19"] { m.earned["day:" + day] = 10 }
        d.magic = m
        XCTAssertEqual(d.dailyVisit(today: "2026-12-20", calendar: cal).day, 3)
        XCTAssertFalse(d.dailyVisit(today: "2026-12-20", calendar: cal).collected)
        XCTAssertEqual(d.dailyVisit(today: "2026-12-21", calendar: cal).day, 1)   // missed the 20th
        m.earned["day:2026-12-20"] = 15
        d.magic = m
        XCTAssertEqual(d.dailyVisit(today: "2026-12-20", calendar: cal).day, 3)
        XCTAssertTrue(d.dailyVisit(today: "2026-12-20", calendar: cal).collected)
        for day in 21...24 { m.earned["day:2026-12-\(day)"] = 10 }
        d.magic = m
        XCTAssertEqual(d.dailyVisit(today: "2026-12-25", calendar: cal).day, 1)   // after day 7 it starts again
    }

    func testMagicMergesBetweenDevices() {
        var a = MagicData(), b = MagicData()
        a.earned = ["pet:2026-12-20": 5]; b.earned = ["pet:2026-12-20": 9, "day:2026-12-20": 10]
        a.owned = ["hearts"]; b.owned = ["snow"]
        a.worn = ["elf": "hearts"]; a.wornAt = ["elf": 100]
        b.worn = ["elf": "snow"]; b.wornAt = ["elf": 200]
        let m = a.merged(with: b)
        XCTAssertEqual(m.earned["pet:2026-12-20"], 9)
        XCTAssertEqual(m.earned["day:2026-12-20"], 10)
        XCTAssertEqual(Set(m.owned), ["hearts", "snow"])
        XCTAssertEqual(m.worn["elf"], "snow")
    }

    func testEveryLookHasItsOwnColourName() {
        let ids = ["cocoa", "gingerbread", "reindeer", "elf", "frost", "midnight",
                   "peach", "coral", "bubblegum", "mint", "vanilla", "stardust",
                   "tiger", "lion", "leopard", "puma", "panther", "rose"]
        for id in ids {
            XCTAssertNil(CopyVariants.name(id, copy: 1), "\(id): the original has no colour name")
            var seen = Set<String>()
            for n in 2...40 {
                guard let name = CopyVariants.name(id, copy: n) else { return XCTFail("\(id) copy \(n) has no name") }
                XCTAssertFalse(seen.contains(name), "\(id) copy \(n) repeats \(name)")
                seen.insert(name)
            }
        }
        XCTAssertNil(CopyVariants.name("blue", copy: 3))     // classic cats have one look
    }

    func testRarityGrowsWithCopies() {
        XCTAssertEqual(CopyRarity(copy: 2), .common)
        XCTAssertEqual(CopyRarity(copy: 5), .common)
        XCTAssertEqual(CopyRarity(copy: 6), .uncommon)
        XCTAssertEqual(CopyRarity(copy: 11), .rare)
        XCTAssertEqual(CopyRarity(copy: 16), .epic)
        XCTAssertEqual(CopyRarity(copy: 21), .legendary)
        XCTAssertEqual(CopyVariants.tint("cocoa", copy: 3)?.gradient.count, 1)
        XCTAssertEqual(CopyVariants.tint("cocoa", copy: 7)?.gradient.count, 2)
        XCTAssertEqual(CopyVariants.tint("cocoa", copy: 12)?.gradient.count, 3)
        XCTAssertNotNil(CopyVariants.tint("tiger", copy: 6)?.hue2)
        for n in 6...30 {
            let g = CopyVariants.tint("cocoa", copy: n)!.gradient
            XCTAssertEqual(Set(g).count, g.count, "copy \(n) repeats a colour in its gradient")
        }
    }

    func testBellyIsAFavouriteSpotNow() {
        XCTAssertFalse(Zone.belly.disliked)
        XCTAssertEqual(Zone.belly.profile.irr, 0)
    }

    // MARK: Cozy Corner

    func testCozyEachCatHasItsOwnCornerAndChoicesStandAlone() {
        var d = CollectionData()
        d.opened = 100   // 500 treats from boxes
        let c0 = d.cozyData
        XCTAssertNil(c0.room(for: "blue"), "no room until one is picked")
        XCTAssertTrue(c0.items(for: "blue").isEmpty, "nothing appears by itself, not even the free starters")
        XCTAssertFalse(c0.isSetUp("blue"))
        let before = d.treats
        var c = CozyData()
        c.owned = ["cloud", "cabin"]
        var blue = CozyLook()
        blue.placed = ["toy": "yarn"]; blue.placedAt = ["toy": 1]          // only the yarn ball: no room, no bed
        var white = CozyLook()
        white.room = "cabin"; white.roomAt = 1
        white.placed = ["bed": "cloud"]; white.placedAt = ["bed": 1]
        c.cats = ["blue": blue, "white": white]
        d.cozy = c
        XCTAssertEqual(d.treats, before - 90 - 150)
        XCTAssertNil(d.cozyData.room(for: "blue"))
        XCTAssertEqual(d.cozyData.items(for: "blue").map(\.value.id), ["yarn"])
        XCTAssertTrue(d.cozyData.isSetUp("blue"))
        XCTAssertEqual(d.cozyData.room(for: "white")?.id, "cabin")
        XCTAssertEqual(d.cozyData.item(on: .bed, for: "white")?.id, "cloud")
        XCTAssertNil(d.cozyData.item(on: .toy, for: "white"))
        XCTAssertNil(d.cozyData.room(for: "ginger"))
        // an item that isn't owned never shows, even if a device says it stands there
        c.cats["blue"]?.placed["floor"] = "fountain"; c.cats["blue"]?.placedAt["floor"] = 2
        XCTAssertNil(c.item(on: .floor, for: "blue"))
    }

    func testCozyMergeKeepsPurchasesAndNewestChoicePerCat() {
        var a = CozyData(), b = CozyData()
        var la = CozyLook(); la.room = "sunny"; la.roomAt = 10; la.placed = ["bed": "moon"]; la.placedAt = ["bed": 10]
        var lb = CozyLook(); lb.room = "attic"; lb.roomAt = 20; lb.placed = ["bed": "donut"]; lb.placedAt = ["bed": 5]
        a.owned = ["moon"]; a.cats = ["blue": la]
        b.owned = ["attic"]; b.cats = ["blue": lb, "white": lb]
        let m = a.merged(with: b)
        XCTAssertEqual(Set(m.owned), ["moon", "attic"])
        XCTAssertEqual(m.cats["blue"]?.room, "attic")
        XCTAssertEqual(m.cats["blue"]?.placed["bed"], "moon")
        XCTAssertEqual(m.cats["white"]?.room, "attic")
        // old saved data (no Cozy Corner, or the first shared-room test build) still loads
        let old = try! JSONDecoder().decode(CozyData.self, from: Data("{}".utf8))
        XCTAssertEqual(old, CozyData())
        let shared = try! JSONDecoder().decode(CozyData.self, from: Data(#"{"owned":["moon"],"room":"sunny","placed":{"bed":"moon"}}"#.utf8))
        XCTAssertEqual(shared.owned, ["moon"])
        XCTAssertTrue(shared.cats.isEmpty)
    }

    func testCozyBedsSeatTheCat() {
        for i in CozyItem.on(.bed) { XCTAssertNotNil(CozyLayout.beds[i.id], i.id) }
        let size = CGSize(width: 390, height: 844)
        let floorY = CatArt.roomFrame(size).floorY
        for i in CozyItem.on(.bed) {
            let f = CozyLayout.frame(i, in: size), b = CozyLayout.bed(i)
            XCTAssertEqual(f.minY + b.seat * f.height, floorY, accuracy: 0.5, "\(i.id): the cat's paws rest on its seat")
            XCTAssertEqual(f.minX + b.cx * f.width, size.width / 2, accuracy: 0.5, i.id)
        }
    }

    func testCozyThingsHaveFixedPlacesThatDontOverlap() {
        for size in [CGSize(width: 390, height: 844), CGSize(width: 375, height: 667), CGSize(width: 440, height: 956)] {
            let (u, floorY) = CatArt.roomFrame(size)
            for i in CozyItem.on(.wall) {
                let f = CozyLayout.frame(i, in: size)
                XCTAssertGreaterThanOrEqual(f.minY, size.height * 0.13, i.id)
                XCTAssertLessThan(f.maxY, floorY - 0.97 * u, "\(i.id) stays above the cat's ears")
            }
            for t in CozyItem.on(.toy) {
                for fl in CozyItem.on(.floor) {
                    let a = CozyLayout.frame(t, in: size), b = CozyLayout.frame(fl, in: size)
                    XCTAssertFalse(a.intersects(b), "\(t.id) and \(fl.id) at \(size)")
                    XCTAssertLessThanOrEqual(max(a.maxY, b.maxY), size.height * 0.876, "above the cat picker")
                }
            }
        }
    }

    func testCozyItemsHaveArtAndSpots() {
        XCTAssertEqual(CozyItem.all.count, 32)
        XCTAssertEqual(Set(CozyItem.all.map(\.id)).count, 32)
        for s in CozySpot.allCases { XCTAssertFalse(CozyItem.on(s).isEmpty, s.rawValue) }
        for i in CozyItem.all { XCTAssertNotNil(UIImage(named: i.art, in: Bundle(for: CollectionStore.self), with: nil), i.art) }
        for r in CozyRoom.all { XCTAssertNotNil(UIImage(named: r.art, in: Bundle(for: CollectionStore.self), with: nil), r.art) }
    }
}
