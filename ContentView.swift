import SwiftUI
import Combine

// MARK: - Screen

struct ContentView: View {
    @ObservedObject private var store = CollectionStore.shared
    @ObservedObject private var schedule = SaleSchedule.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    @State private var intensity: CGFloat = 0
    @State private var irritation: CGFloat = 0
    @State private var squish: CGFloat = 0
    @State private var lean = CGPoint.zero
    @State private var leanTarget = CGPoint.zero
    @State private var touching = false
    @GestureState private var fingerDown = false
    @State private var zone: Zone?
    @State private var lastPoint: CGPoint?
    @State private var phase: Double = 0
    @State private var tailPhase: Double = 0
    @State private var clock: Double = 0
    @State private var pitch: Float = 100
    @State private var rate: Float = 24
    @State private var rough: Float = 0.2
    private let purr = Purr.shared
    @State private var words: [ComicWord] = []
    @State private var wordTimer: Double = 0
    @State private var chimeTimer: Double = 0
    @State private var voiceTimer: Double = 0
    /// seconds left with the mouth open after a meow
    @State private var meowTimer: Double = 0
    /// Glow Fluff: sparkles flying out from under the finger
    @State private var sparkles: [PetSparkle] = []
    /// finger travel since the last sparkle (points)
    @State private var sparkleTrail: CGFloat = 0
    /// seconds until the next purr burst of sparkles
    @State private var sparkleBurst: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Rainbow Trail takes its colours in turn
    @State private var sparkleCount = 0
    /// seconds until a magic may make its sound again
    @State private var magicSoundTimer: Double = 0
    /// Northern Lights: how strongly the sky glows (rises while petting, fades after)
    @State private var skyGlow: CGFloat = 0
    /// Northern Lights: this time's colour mix (a new one each time the sky lights up again)
    @State private var skyColors: [UInt32] = AuroraSky.palettes[0]
    /// seconds of purring since the last treat (a treat per purring minute)
    @State private var purrSeconds: Double = 0
    @State private var showMagic = false
    /// Cozy Corner screen (rooms and things in them)
    @State private var showCozy = false
    /// when the toy was last tapped (clock time); it hops for 0.6 s
    @State private var toyTapped: Double?
    @State private var showMagicShop = false
    /// the shop opens on the Treats page (from the daily visit dot)
    @State private var magicShopTreats = false

    // Phase 2 screens
    @State private var showPopup = false
    @State private var opening = false
    @State private var showCollection = false
    @State private var showOdds = false
    @State private var themeOpen = false
    @State private var showShop = false
    /// Debug builds: pocketpurr://looks shows every cat's copy looks, from Common to Legendary
    @State private var showLooksPreview = false
    @State private var looksQuery: URL?
    /// the one-time "New: Glow Fluff" pop-up (any newly released paid series)
    @State private var introSeries: Series?
    /// what the shop opens on when the intro pop-up sends the player there
    @State private var shopStart: (series: Series, pass: Bool)?
    /// which series the box pop-up and the opening screen are for
    @State private var boxSeries: Series = Catalog.christmas

    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    private let ink = Color(red: 0.28, green: 0.20, blue: 0.17)

    private var breed: Breed { store.selectedBreed }
    /// what flies out of this cat while petted (Pet Magic, or a Glow Fluff cat's own sparkles)
    private var magic: Magic? { store.activeMagic(for: breed) }
    /// Cozy Corner: the room behind the cat (nil = the plain background) and what stands in it
    private var room: CozyRoom? { store.activeRoom }
    private var roomItems: [CozySpot: CozyItem] {
        var d: [CozySpot: CozyItem] = [:]
        for s in CozySpot.allCases { d[s] = store.cozyItem(on: s) }
        return d
    }
    private var toyHop: CGFloat { toyTapped.map { CGFloat(min(1, max(0, (clock - $0) / 0.6))) } ?? 0 }

    /// the cat as it looks right now (drawing + hit-testing live in CatArt.swift)
    private var art: CatArt {
        CatArt(breed: breed, placement: room == nil ? .screen : .room, intensity: intensity, irritation: irritation, squish: squish, lean: lean,
               touching: touching, zone: zone, phase: phase, tailPhase: tailPhase, clock: clock, meow: meowTimer > 0, words: words,
               onDark: colorScheme == .dark, quietJoy: magic != nil)
    }

    private var label: String {
        if touching, let z = zone { return irritation > 0.5 ? "Enough! 😾" : z.profile.title }
        return intensity > 0.05 ? "" : "Pet the cat with your finger"
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Palette.cream.ignoresSafeArea()
                if let room = room {
                    CozyRoomPicture(room: room).ignoresSafeArea()
                    CozyBackItems(items: roomItems, size: geo.size)
                } else if colorScheme == .dark {
                    // a faint warm glow behind the cat, so dark cats don't disappear into the background
                    RadialGradient(colors: [Color(red: 1, green: 0.84, blue: 0.67).opacity(0.13), .clear],
                                   center: UnitPoint(x: 0.5, y: 0.5), startRadius: 0, endRadius: geo.size.width * 0.55)
                        .frame(width: geo.size.width * 0.92, height: geo.size.height * 0.5)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.52)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if let m = magic, m.backdrop, skyGlow > 0.01 {
                    Canvas { ctx, size in
                        AuroraSky.draw(in: ctx, size: size, time: reduceMotion ? 0.9 : clock, strength: skyGlow, colors: skyColors)
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                Canvas { ctx, size in art.drawCat(ctx, size) }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let p = value.location
                                let z = art.zoneAt(p, art.makeGeo(geo.size))
                                if let z, z.disliked, zone != z { wordTimer = 0 }
                                if z == .ears, zone != .ears, breed.id == "elf" || breed.id == "midnight" {
                                    purr.play(.jingle)
                                    addWord("Jingle!", angry: false)
                                }
                                zone = z
                                touching = (z != nil)
                                guard let z else { lastPoint = nil; return }
                                if let last = lastPoint {
                                    let dx = p.x - last.x, dy = p.y - last.y
                                    intensity = min(z.profile.cap, intensity + hypot(dx, dy) / 600 * z.profile.gain)
                                    trailSparkles(at: p, moved: hypot(dx, dy), zone: z)
                                }
                                lastPoint = p
                                let nx = (p.x - geo.size.width / 2) / (geo.size.width / 2)
                                let ny = (p.y - geo.size.height / 2) / (geo.size.height / 2)
                                leanTarget = CGPoint(x: max(-1, min(1, nx)), y: max(-1, min(1, ny)))
                            }
                            .updating($fingerDown) { _, state, _ in state = true }
                            .onEnded { _ in releaseFinger() }
                    )
                    // onEnded is not called when the system cancels the gesture
                    // (e.g. a long hold), so also react to the finger going up.
                    .onChange(of: fingerDown) { down in
                        if !down { releaseFinger() }
                    }
                    .accessibilityLabel("\(breed.name) cat. Drag on the cat to pet it.")
                if room != nil, let toy = roomItems[.toy] {
                    CozyToy(item: toy, size: geo.size, hop: toyHop) { playWithToy(toy) }
                }
                Canvas { ctx, _ in PetSparkle.draw(sparkles, in: ctx) }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                VStack(spacing: 0) {
                    topBar
                    Spacer()
                    breedPicker
                }

                if themeOpen {
                    // tap anywhere else to close
                    Color.black.opacity(0.001).ignoresSafeArea()
                        .onTapGesture { themeOpen = false }
                        .zIndex(2)
                    ThemePanel(open: $themeOpen)
                        .padding(.leading, 18)
                        .padding(.top, 8 + 48 + 12 + 48 + 8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .topLeading)))
                        .zIndex(3)
                }
                if showPopup {
                    BoxPopupView(store: store,
                                 series: boxSeries,
                                 onOpen: { showPopup = false; opening = true },
                                 onLater: { showPopup = false; showIntroSoon() },
                                 onOdds: { showOdds = true })
                        .transition(.opacity)
                        .zIndex(1)
                }
                if let s = introSeries {
                    SeriesIntroView(store: store,
                                    series: s,
                                    onBought: {
                                        introSeries = nil
                                        boxSeries = s
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                            if store.unopened(s) > 0 { showPopup = true }
                                        }
                                    },
                                    onShop: { pass in
                                        introSeries = nil
                                        shopStart = (s, pass)
                                        showShop = true
                                    },
                                    onClose: { introSeries = nil })
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: showPopup)
            .animation(.easeInOut(duration: 0.2), value: introSeries?.id)
            .animation(.easeOut(duration: 0.15), value: themeOpen)
        }
        .onReceive(timer) { _ in tick() }
        .onAppear { checkBoxes() }
        .onChange(of: scenePhase) { p in
            if p == .active { checkBoxes() } else { hush() }
        }
        // every sound stops when another cat is picked or anything opens over the cat
        .onChange(of: breed.pickID) { _ in hush() }
        .onChange(of: covered) { c in if c { hush() } }
        .onOpenURL { url in openLink(url) }
        .fullScreenCover(isPresented: $opening, onDismiss: showIntroSoon) {
            BoxOpeningView(store: store,
                           series: boxSeries,
                           onPet: { id in store.select(id); opening = false },
                           onCollection: {
                               opening = false
                               DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showCollection = true }
                           },
                           onClose: { opening = false })
        }
        .fullScreenCover(isPresented: $showCollection) {
            CollectionView(store: store,
                           onPet: { id in store.select(id); showCollection = false },
                           onClose: { showCollection = false },
                           onShop: {
                               showCollection = false
                               DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showShop = true }
                           },
                           onMagic: {
                               showCollection = false
                               magicShopTreats = false
                               DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showMagicShop = true }
                           })
        }
        .fullScreenCover(isPresented: $showShop, onDismiss: { shopStart = nil }) {
            ShopView(store: store,
                     onOpenBox: { s in
                         showShop = false
                         boxSeries = s
                         DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                             if store.unopened(s) > 0 { showPopup = true }
                         }
                     },
                     onClose: { showShop = false },
                     startSeries: shopStart?.series,
                     startWithPass: shopStart?.pass ?? false)
        }
        .sheet(isPresented: $showOdds) { OddsSheet(store: store, series: boxSeries) }
        .sheet(isPresented: $showMagic) {
            MagicPickerSheet(store: store, cat: breed,
                             onShop: {
                                 showMagic = false
                                 magicShopTreats = false
                                 DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showMagicShop = true }
                             })
        }
        .fullScreenCover(isPresented: $showCozy) {
            CozyCornerView(store: store, cat: breed, onClose: { showCozy = false })
        }
        .fullScreenCover(isPresented: $showMagicShop) {
            MagicShopView(store: store, cat: breed, startOnTreats: magicShopTreats, onClose: { showMagicShop = false })
        }
        .sheet(isPresented: $showLooksPreview) { LooksPreview(url: looksQuery) }
    }

    // MARK: - Top bar: collection, hint, gift

    private var topBar: some View {
        HStack(alignment: .top) {
            VStack(spacing: 12) {
                Button { showCollection = true } label: {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(Palette.hint)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Palette.chip))
                }
                .accessibilityLabel("My cats")

                ThemeMenuButton(open: $themeOpen)
            }

            Spacer()
            Text(label)
                .font(.system(.title3, design: .rounded))
                .foregroundColor(room == nil ? Palette.hint : Palette.ink)
                .multilineTextAlignment(.center)
                // over a room picture the hint sits on a soft pill so it stays readable
                .padding(.horizontal, room == nil || label.isEmpty ? 0 : 12)
                .padding(.vertical, room == nil || label.isEmpty ? 0 : 6)
                .background(Capsule().fill(Palette.card.opacity(room == nil || label.isEmpty ? 0 : 0.85)))
                .padding(.top, 12)
                .animation(.easeInOut(duration: 0.25), value: label)
            Spacer()

            VStack(spacing: 12) {
                giftButton
                shopButton
                magicButton
                roomButton
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    private var giftButton: some View {
        Button {
            if store.totalUnopened > 0 {
                boxSeries = store.nextBoxSeries
                showPopup = true
            } else {
                showCollection = true
            }
        } label: {
            Image(systemName: "gift")
                .font(.system(size: 21, weight: .semibold))
                .foregroundColor(Palette.giftIcon)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chip))
                .overlay(alignment: .topTrailing) {
                    if store.totalUnopened > 0 {
                        Text("\(store.totalUnopened)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 20, minHeight: 20)
                            .background(Capsule().fill(Palette.red))
                            .overlay(Capsule().stroke(Palette.cream, lineWidth: 2))
                            .offset(x: 3, y: -3)
                    }
                }
        }
        .accessibilityLabel(store.totalUnopened > 0 ? "Surprise boxes: \(store.totalUnopened) unopened" : "Surprise boxes: none right now")
    }

    /// Pet Magic: what flies out of this cat while petted. A dot while today's daily treats wait.
    private var magicButton: some View {
        Button { showMagic = true } label: {
            Image(systemName: "wand.and.stars")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Palette.giftIcon)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chip))
                .overlay(alignment: .topTrailing) {
                    if !store.dailyVisit().collected {
                        Circle()
                            .fill(Color(hex: 0xF29A6B))
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(Palette.cream, lineWidth: 2))
                            .offset(x: 1, y: -1)
                    }
                }
        }
        .accessibilityLabel("Pet Magic" + (store.dailyVisit().collected ? "" : ", daily treats waiting"))
    }

    /// Cozy Corner: rooms, beds, toys and decor. A dot until a room has been picked once.
    private var roomButton: some View {
        Button { showCozy = true } label: {
            Image(systemName: "house")
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(Palette.giftIcon)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chip))
                .overlay(alignment: .topTrailing) {
                    if store.cozyData.room == nil {
                        Circle()
                            .fill(Palette.red)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(Palette.cream, lineWidth: 2))
                            .offset(x: 1, y: -1)
                    }
                }
        }
        .accessibilityLabel("Cozy Corner" + (room.map { ", \($0.name)" } ?? ""))
    }

    /// Tap the toy: it hops and the cat pounces at it with a happy mrrp.
    private func playWithToy(_ toy: CozyItem) {
        toyTapped = clock
        guard !touching else { return }
        lean = CGPoint(x: -0.9, y: 0.2)
        squish = 0.8
        if toy.id == "jingle" { purr.play(.jingle) }
        purr.say(.mrrow, cat: breed.id)
        meowTimer = 0.55
        addWord(["Pounce!", "Mrrp!", "Got it!", "Again!"].randomElement()!, angry: false)
    }

    /// Box shop (Glow Fluff). A sparkle dot until it has been opened once.
    private var shopButton: some View {
        Button { showShop = true } label: {
            ShopBagIcon()
                .stroke(Palette.giftIcon, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .frame(width: 22, height: 22)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chip))
                .overlay(alignment: .topTrailing) {
                    if newInShop {
                        Circle()
                            .fill(LinearGradient(colors: [Color(hex: 0xFF8AD0), Color(hex: 0xA36BFF)], startPoint: .top, endPoint: .bottom))
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(Palette.cream, lineWidth: 2))
                            .offset(x: 1, y: -1)
                    }
                }
        }
        .accessibilityLabel(newInShop ? "Box shop, new cats" : "Box shop")
    }

    /// a series on sale whose shop hasn't been opened yet
    private var newInShop: Bool {
        schedule.shopSeries().contains { schedule.isOnSale($0) && !store.shopSeen($0) }
    }

    // MARK: - Picker: owned cats only

    private var breedPicker: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(store.pickerBreeds, id: \.id) { b in
                        let selected = b.id == breed.id
                        let isNew = store.isNew(b.id)
                        Button { store.select(b.id) } label: {
                            HStack(spacing: 9) {
                                Circle()
                                    .fill(chipFill(b))
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().stroke(Palette.chipInk.opacity(0.15), lineWidth: 1))
                                    .overlay(alignment: .bottomTrailing) {
                                        // a later copy: a dot in its own accent colour
                                        if let t = b.tint, t.hue == nil {
                                            Circle().fill(Color(hex: t.star ?? t.accent))
                                                .frame(width: 10, height: 10)
                                                .overlay(Circle().stroke(Palette.chip, lineWidth: 1.5))
                                                .offset(x: 3, y: 3)
                                        }
                                    }
                                Text(b.name).font(.system(size: 16))
                                if let s = Catalog.series(of: b.id), s.paid != nil { SeriesMark(series: s) } else if b.isBoxed { SnowflakeMark() }
                            }
                            .padding(.leading, 14)
                            .padding(.trailing, 18)
                            .frame(height: 46)
                            .background(Capsule().fill(selected ? Palette.chipOn : Palette.chip))
                            .overlay(alignment: .topTrailing) {
                                if isNew {
                                    Circle().fill(Palette.red)
                                        .frame(width: 10, height: 10)
                                        .overlay(Circle().stroke(Palette.cream, lineWidth: 2))
                                        .offset(x: -3, y: 1)
                                }
                            }
                            .foregroundColor(Palette.chipInk)
                        }
                        .id(b.id)
                        .accessibilityLabel(b.name + (b.isBoxed ? ", " + (Catalog.series(of: b.id)?.name ?? "") : "") + (isNew ? ", new" : ""))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
            }
            .onAppear { proxy.scrollTo(breed.id, anchor: .center) }
            .onChange(of: breed.id) { id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .padding(.bottom, 12)
    }

    private func chipFill(_ b: Breed) -> AnyShapeStyle {
        switch b.id {
        case "elf":
            return AnyShapeStyle(AngularGradient(gradient: Gradient(stops: [
                .init(color: Color(hex: 0xFBF6EE), location: 0), .init(color: Color(hex: 0xFBF6EE), location: 0.5),
                .init(color: Color(hex: 0xE8964A), location: 0.5), .init(color: Color(hex: 0xE8964A), location: 0.75),
                .init(color: Color(hex: 0x3A3438), location: 0.75), .init(color: Color(hex: 0x3A3438), location: 1)]),
                center: .center))
        case "midnight":
            return AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x1E2547), b.auroraColors[1]], startPoint: .top, endPoint: .bottom))
        default:
            if let look = b.glow {
                return AnyShapeStyle(RadialGradient(colors: look.chip, center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 14))
            }
            let two = b.pattern == .tabby || b.pattern == .points
            return AnyShapeStyle(LinearGradient(colors: [b.base, two ? b.mark : b.base], startPoint: .top, endPoint: .bottom))
        }
    }

    // MARK: - Boxes

    private func checkBoxes() {
        store.refreshFreeBoxes()
        Task {
            await SaleSchedule.shared.refresh()   // which paid series are on sale (set in the backend)
            await Shop.shared.refresh()       // pass daily boxes, unfinished purchases
            if store.shouldShowPopupToday() && !opening && !showCollection && !showShop {
                store.markPopupShown()
                boxSeries = store.nextBoxSeries
                showPopup = true
            } else {
                showIntroIfNew()
            }
        }
    }

    // MARK: - "New: Glow Fluff" pop-up

    /// series id → when its pop-up was last shown on this device
    private static let introShownKey = "seriesIntroLastShown.v1"
    /// the pop-up comes back at most this often
    private static let introEvery: TimeInterval = 3 * 24 * 60 * 60

    /// after the box pop-up or box opening closes, once the screen has settled
    private func showIntroSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { showIntroIfNew() }
    }

    /// Shows the newest paid series on sale at most once every 3 days, until the player buys
    /// a box or pass of it (or already has one of its cats). Never on top of another screen.
    private func showIntroIfNew() {
        guard introSeries == nil, !showPopup, !opening, !showCollection, !showShop, !showOdds, !themeOpen else { return }
        let now = Date()
        var last = UserDefaults.standard.dictionary(forKey: Self.introShownKey) as? [String: Double] ?? [:]
        guard let s = schedule.shopSeries().reversed().first(where: { s in
            schedule.isOnSale(s) && !store.hasBought(s) && store.found(in: s) == 0
                && now.timeIntervalSince1970 - (last[s.id] ?? 0) >= Self.introEvery
        }) else { return }
        last[s.id] = now.timeIntervalSince1970
        UserDefaults.standard.set(last, forKey: Self.introShownKey)
        introSeries = s
    }

    /// pocketpurr://christmas (the App Store in-app event link), pocketpurr://box and pocketpurr://glow-intro
    /// open the surprise box pop-up, or My cats when there is no box to open.
    private func openLink(_ url: URL) {
        guard url.scheme?.lowercased() == "pocketpurr" else { return }
        themeOpen = false
        showOdds = false
        introSeries = nil
        guard !opening else { return }
        #if DEBUG
        if url.host?.lowercased() == "looks" { looksQuery = url; showLooksPreview = true; return }
        #endif
        store.refreshFreeBoxes()
        if url.host?.lowercased() == "glow-intro" {   // pocketpurr://glow-intro: the "New: Glow Fluff" pop-up, any time
            showPopup = false
            showCollection = false
            showShop = false
            introSeries = Catalog.glow
            return
        }
        if ["glow", "cubs", "shop"].contains(url.host?.lowercased() ?? "") {   // pocketpurr://glow, pocketpurr://cubs
            showPopup = false
            showCollection = false
            showShop = true
            return
        }
        if store.unopened > 0 {
            boxSeries = Catalog.christmas
            store.markPopupShown()
            showCollection = false
            showPopup = true
        } else {
            showPopup = false
            showCollection = true
        }
    }

    // MARK: - Logic

    /// a pop-up, panel or screen is over the cat
    private var covered: Bool {
        showPopup || opening || showCollection || showShop || showOdds || themeOpen || introSeries != nil
            || showMagic || showMagicShop || showCozy
    }

    /// Stops every sound at once (purr, bells, meows) and lets the cat settle, e.g. when another cat
    /// is picked or a screen or pop-up opens. The jingle used to ring on into the next cat.
    private func hush() {
        purr.stopAll()
        releaseFinger()
        intensity = 0
        irritation = 0
        words = []
        sparkles = []
        sparkleTrail = 0
        wordTimer = 0
        chimeTimer = 0
        voiceTimer = 0
        meowTimer = 0
    }

    private func releaseFinger() {
        touching = false
        zone = nil
        lastPoint = nil
    }

    private func tick() {
        clock += 1.0 / 60.0
        phase += 0.04 + Double(intensity) * 0.1 + Double(irritation) * 0.1
        // the tail has its own slow, smooth clock so it sways instead of rattling
        tailPhase += 0.03 + Double(intensity) * 0.015 + Double(irritation) * 0.10
        updateWords()
        if touching, let z = zone {
            let p = z.profile
            intensity = intensity > p.cap ? max(p.cap, intensity - 0.01)
                                          : min(p.cap, intensity + 0.004 * p.gain)
            if z.disliked {
                // tail or paws: no purring at all, he's cross straight away
                intensity = max(0, intensity - 0.04)
                irritation = min(1, max(irritation, 0.55) + p.irr)
            } else {
                irritation = max(0, irritation - 0.012)
            }
            pitch += (p.pitch - pitch) * 0.04
            rate += (p.rate - rate) * 0.04
            rough += (p.rough - rough) * 0.04
            if intensity > 0.3 { store.markSeen(breed.id) }   // petted once: the "new" dot goes away
        } else {
            intensity = max(0, intensity - 0.007)
            irritation = max(0, irritation - 0.012)
            leanTarget = .zero
        }
        let target: CGFloat = touching ? (0.3 + 0.7 * intensity) * (1 - irritation * 0.8) : 0
        squish += (target - squish) * 0.10
        lean.x += (leanTarget.x - lean.x) * 0.12
        lean.y += (leanTarget.y - lean.y) * 0.12
        let level = touching && zone?.disliked == true ? 0 : intensity * max(0, 1 - irritation * 1.3)
        purr.update(level: Float(level), pitch: pitch, rate: rate, rough: rough)

        updateSparkles(level: level)

        // Treats: one for every minute the cat purrs (up to a daily cap, see CollectionStore.addPetMinute)
        if touching && level > 0.3 {
            purrSeconds += 1.0 / 60.0
            if purrSeconds >= 60 { purrSeconds -= 60; store.addPetMinute() }
        }

        // Midnight Star: a soft bell chime layered on the purr
        chimeTimer -= 1.0 / 60.0
        if breed.id == "midnight", level > 0.5, chimeTimer <= 0 {
            purr.play(.chime)
            chimeTimer = 3.2
        }
    }

    /// Glow Fluff: a sparkle for every bit the finger travels (more strokes, more sparkles)
    private func trailSparkles(at p: CGPoint, moved: CGFloat, zone z: Zone) {
        guard let m = magic, !z.disliked, irritation < 0.5 else { return }
        let spacing: CGFloat = reduceMotion ? 40 : 14
        sparkleTrail += moved
        while sparkleTrail >= spacing {
            sparkleTrail -= spacing
            if sparkles.count < PetSparkle.cap { sparkles.append(.make(at: p, magic: m, index: sparkleCount)); sparkleCount += 1 }
            magicSound(m)
        }
    }

    /// A magic's little sound, at most about every 1.4 s so it never chatters.
    private func magicSound(_ m: Magic) {
        guard magicSoundTimer <= 0 else { return }
        purr.playMagic(m.sound)
        magicSoundTimer = 1.4
    }

    /// Moves the sparkles, and while the cat purrs hard, puffs a few more out from under the finger.
    private func updateSparkles(level: CGFloat) {
        let dt = 1.0 / 60.0
        if !sparkles.isEmpty {
            for i in sparkles.indices { sparkles[i].step(dt) }
            sparkles.removeAll { $0.age >= $0.life }
        }
        sparkleBurst -= dt
        magicSoundTimer -= dt
        // Northern Lights: the sky lights up as the cat purrs and fades slowly after
        if magic?.backdrop == true {
            let want: CGFloat = touching && irritation < 0.5 ? min(1, 0.35 + level * 0.9) : 0
            // lighting up from dark: pick a different colour mix from last time
            if want > 0, skyGlow < 0.02 {
                skyColors = AuroraSky.palettes.filter { $0 != skyColors }.randomElement() ?? skyColors
            }
            skyGlow += (want - skyGlow) * (want > skyGlow ? 0.03 : 0.012)
        } else {
            skyGlow = 0
        }
        guard !reduceMotion, touching, level > 0.55, sparkleBurst <= 0,
              let m = magic, let p = lastPoint else { return }
        for _ in 0..<7 where sparkles.count < PetSparkle.cap {
            sparkles.append(.make(at: p, magic: m, burst: true, index: sparkleCount))
            sparkleCount += 1
        }
        magicSound(m)
        sparkleBurst = 0.7
    }

    private func updateWords() {
        let dt = 1.0 / 60.0
        for i in words.indices {
            words[i].age += dt
            words[i].x += words[i].vx * CGFloat(dt)
            words[i].y += words[i].vy * CGFloat(dt)
        }
        words.removeAll { $0.age >= $0.life }

        wordTimer -= dt
        voiceTimer -= dt
        meowTimer -= dt
        // one word per spot around the cat: wait until a spot's last word has faded out
        guard wordTimer <= 0, freeLane() != nil else { return }
        let annoyed = (touching && zone?.disliked == true) || irritation > 0.4
        if touching && annoyed {
            // a meow or hiss at most about every 1.5 s, angry faces in between
            if voiceTimer <= 0 {
                let sound = complaint()
                purr.say(sound, cat: breed.id)
                meowTimer = 0.55
                addWord(sound.word, angry: true)
                voiceTimer = 1.0
            } else {
                addWord(["😾", "🙀", "😾"].randomElement()!, angry: true)
            }
            wordTimer = 0.75
        } else if magic != nil {
            // Pet Magic (and Glow Fluff's own sparkles) instead of happy words and emoji
        } else if intensity > 0.2 && (touching || intensity > 0.5) {
            let special = Catalog.specialWords(breed.id)
            let r = Double.random(in: 0...1)
            let text = touching && zone == .belly && r < 0.45
                ? ["Belly rubs!", "Mrrrr~", "♥", "😻", "Prrrrr", "More!", "♥ ♥"].randomElement()!   // he loves it
                : !special.isEmpty && r > 0.7
                ? special.randomElement()!
                : ["Purr", "Purrr", "Prrr", "Purr~", "Mrrr", "Purr", "♥", "😻", "😽", "😺"].randomElement()!
            addWord(text, angry: false)
            wordTimer = max(0.2, 0.6 - 0.4 * Double(intensity))
        }
    }

    /// what the cat says when you scratch where he doesn't like it
    private func complaint() -> CatSound {
        let r = Double.random(in: 0...1)
        switch zone {
        case .tail:    // he hates it: a surprised mew, then hissing
            if irritation > 0.3 { return r < 0.5 ? .hiss : (r < 0.8 ? .spit : .shh) }
            return r < 0.6 ? .mewQuestion : .hiss
        case .belly:   // grumbles first, shushes you when it goes on
            if irritation > 0.5 { return r < 0.6 ? .shh : .mrrow }
            return r < 0.5 ? .mrrow : .mew
        case .paws:
            return r < 0.6 ? .mew : .mewQuestion
        default:       // petted too much somewhere he likes
            return r < 0.5 ? .mrrow : .shh
        }
    }

    /// a spot around the cat with no word showing, or nil
    private func freeLane() -> Int? { ComicLane.pick(busy: Set(words.map(\.lane))) }

    /// Adds a comic word at a free spot (mostly above the head). Skipped while every spot is taken,
    /// so words never pile up on top of each other.
    private func addWord(_ text: String, angry: Bool) {
        guard let lane = freeLane() else { return }
        let l = ComicLane.all[lane]
        let w = ComicWord(text: text,
                          x: l.x + CGFloat.random(in: -0.03...0.03),
                          y: l.y + CGFloat.random(in: -0.02...0.02),
                          vx: l.vx,
                          vy: l.vy * CGFloat.random(in: 0.9...1.1),
                          life: angry ? 1.3 : 1.6,
                          angle: l.angle + Double.random(in: -3...3),
                          size: angry ? 0.085 : CGFloat.random(in: 0.060...0.078),
                          angry: angry,
                          lane: lane)
        words.append(w)
    }
}

#Preview {
    ContentView()
}


// MARK: - Appearance menu

/// Round button under "My cats"; opens the appearance panel.
/// (A system Menu here lost taps on some phones because the cat redraws 60 times a second.)
struct ThemeMenuButton: View {
    @Binding var open: Bool
    @AppStorage(ThemeMode.key) private var themeRaw = ThemeMode.system.rawValue
    private var mode: ThemeMode { ThemeMode(rawValue: themeRaw) ?? .system }

    var body: some View {
        Button { open.toggle() } label: {
            Image(systemName: mode.icon)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(Palette.hint)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Palette.chip))
        }
        .accessibilityLabel("Appearance: " + mode.title)
        .onAppear { mode.apply() }
    }
}

/// System / Light / Dark, remembered between launches.
struct ThemePanel: View {
    @Binding var open: Bool
    @AppStorage(ThemeMode.key) private var themeRaw = ThemeMode.system.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ThemeMode.allCases) { m in
                Button {
                    themeRaw = m.rawValue
                    m.apply()
                    open = false
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: m.icon).frame(width: 22)
                        Text(m.title).font(.system(size: 17, design: .rounded))
                        Spacer(minLength: 16)
                        if m.rawValue == themeRaw {
                            Image(systemName: "checkmark").font(.system(size: 15, weight: .bold))
                        }
                    }
                    .foregroundColor(Palette.chipInk)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(m.rawValue == themeRaw ? .isSelected : [])
                if m != ThemeMode.allCases.last { Divider().padding(.leading, 50) }
            }
        }
        .frame(width: 200)
        .background(RoundedRectangle(cornerRadius: 16).fill(Palette.chip))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.chipInk.opacity(0.08), lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }
}

#if DEBUG
/// Debug only (pocketpurr://looks): every boxed cat's copy looks side by side, without touching the collection.
/// Optional: ?ids=cocoa,elf&copies=11,16,21
struct LooksPreview: View {
    var url: URL?
    private var query: [String: [String]] {
        var q: [String: [String]] = [:]
        for item in URLComponents(url: url ?? URL(string: "x:")!, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            q[item.name] = item.value?.split(separator: ",").map(String.init)
        }
        return q
    }
    private var copies: [Int] { query["copies"]?.compactMap { Int($0) } ?? [1, 2, 6, 11, 16, 21] }
    private var ids: [String] { query["ids"] ?? Catalog.christmas.designs + Catalog.cubs.designs }
    /// faces=1: each cat's four faces side by side (normal, purring, meowing, annoyed)
    private var faces: Bool { query["faces"] != nil || query["tail"] != nil }
    private static let faceStates: [(String, CGFloat, CGFloat, Bool)] =
        [("Normal", 0, 0, false), ("Purr", 0.8, 0, false), ("Meow", 0, 0, true), ("Shush", 0, 0.8, false)]
    /// tail=1: the tail at full swing both ways (annoyed), to check the joint
    private var tailMode: Bool { query["tail"] != nil }
    private var facesBody: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(ids, id: \.self) { id in
                if let b = Catalog.breed(id) {
                    Text(b.name).font(.system(size: 12, weight: .heavy))
                    HStack(spacing: 2) {
                        ForEach(Self.faceStates, id: \.0) { st in
                            Canvas { ctx, size in
                                if tailMode {
                                    let tp = [Double.pi / 4, -Double.pi / 4, Double.pi / 2, -Double.pi / 2][Self.faceStates.firstIndex { $0.0 == st.0 } ?? 0]
                                    CatArt(breed: b, placement: .thumb, intensity: 1, irritation: 1,
                                           tailPhase: tp, clock: 1.0).drawCat(ctx, size)
                                } else {
                                    CatArt(breed: b, placement: .thumb, intensity: st.1, irritation: st.2,
                                           tailPhase: 0.9, clock: 1.0, meow: st.3).drawCat(ctx, size)
                                }
                            }
                            .frame(width: 92, height: 104)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 6)
    }
    var body: some View {
        if faces { facesBody.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).background(Palette.cream.ignoresSafeArea()).foregroundColor(Palette.ink) } else { looksBody }
    }
    private var looksBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(ids, id: \.self) { id in
                    if let b = Catalog.breed(id) {
                        Text(b.name).font(.system(size: 17, weight: .heavy))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(copies, id: \.self) { n in
                                    VStack(spacing: 0) {
                                        CatThumb(breed: b.copy(n), side: 120)
                                        Text(n == 1 ? "Original" : "\(CopyVariants.name(id, copy: n) ?? "?") · \(CopyRarity(copy: n).title) #\(n)")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(n == 1 ? Palette.muted : Color(hex: CopyRarity(copy: n).color))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
    }
}
#else
/// Release builds: never shown (only the Debug pocketpurr://looks link opens it).
struct LooksPreview: View {
    var url: URL?
    var body: some View { EmptyView() }
}
#endif
