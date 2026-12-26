import SwiftUI

// MARK: - 4 · Collection ("My cats")

struct CollectionView: View {
    @ObservedObject var store: CollectionStore
    var onPet: (String) -> Void
    var onClose: () -> Void

    @State private var showOdds = false
    /// the settings panel (theme)
    @State private var settingsOpen = false
    /// the cat whose looks screen is open (a cat with ×2 or more)
    @State private var looksOf: String?
    /// the paid series whose odds sheet is open
    @State private var oddsSeries: String?
    @ObservedObject private var schedule = SaleSchedule.shared
    var onShop: () -> Void = {}
    /// opens the store's Magic tab
    var onMagic: () -> Void = {}
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    private var ownedCount: Int { store.ownedBreeds.count }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                magicStrip
                classicSection
                ForEach(paidShown, id: \.id) { s in paidSection(s) }
                christmasSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
        .overlay(alignment: .topTrailing) {
            if settingsOpen {
                ZStack(alignment: .topTrailing) {
                    // tap anywhere else to close
                    Color.black.opacity(0.001).ignoresSafeArea()
                        .onTapGesture { settingsOpen = false }
                        .accessibilityHidden(true)
                    ThemePanel(open: $settingsOpen)
                        .padding(.trailing, 20)
                        .padding(.top, 12 + 48 + 8)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .topTrailing)))
            }
        }
        .animation(.easeOut(duration: 0.15), value: settingsOpen)
        .sheet(isPresented: $showOdds) { OddsSheet(store: store) }
        .fullScreenCover(isPresented: Binding(get: { looksOf != nil }, set: { if !$0 { looksOf = nil } })) {
            if let id = looksOf {
                CopiesView(store: store, id: id,
                           onPick: { copy in store.pickCopy(id, copy); onPet(id) },
                           onClose: { looksOf = nil })
            }
        }
        .sheet(isPresented: Binding(get: { oddsSeries != nil }, set: { if !$0 { oddsSeries = nil } })) {
            if let s = oddsSeries.flatMap(Catalog.series(id:)) { OddsSheet(store: store, series: s) }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.tile).shadow(color: Palette.ink.opacity(0.08), radius: 5, y: 3))
            }
            .accessibilityLabel("Back to petting")
            VStack(alignment: .leading, spacing: 0) {
                Text("My cats")
                    .font(.system(size: 30, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Text("\(ownedCount) cats in \(2 + paidShown.count) series")
                    .font(.system(size: 14))
                    .foregroundColor(Palette.muted)
            }
            Spacer()
            Button { settingsOpen.toggle() } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.tile).shadow(color: Palette.ink.opacity(0.08), radius: 5, y: 3))
            }
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 4)
    }

    /// The magic the player has, with a way into the store's Magic tab. Each cat's tile shows the magic it wears.
    private var magicStrip: some View {
        let owned = store.ownedMagic
        return Button(action: onMagic) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Your magic · \(owned.count)").font(.system(size: 15, weight: .heavy))
                    Text("\(store.treats) treats · works on every cat").font(.system(size: 12, weight: .semibold)).foregroundColor(Palette.muted)
                }
                Spacer()
                ForEach(owned.prefix(4)) { m in MagicIcon(magic: m, side: 26) }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundColor(Palette.muted)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
        }
        .buttonStyle(.plain)
        .foregroundColor(Palette.ink)
        .accessibilityLabel("Your magic: \(owned.count), \(store.treats) treats. Opens the store.")
    }

    /// the magic a cat wears, if the player picked one (Glow Fluff's own glow isn't shown)
    private func wornMagic(_ id: String) -> Magic? {
        guard let w = store.wornMagicID(id), let m = Magic.by(w), store.ownsMagic(m) else { return nil }
        return m
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 24).fill(Palette.card))
    }

    private var classicSection: some View {
        card {
            HStack(alignment: .firstTextBaseline) {
                Text("Classic").font(.system(size: 18, weight: .heavy)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(Breed.classic.count) of \(Breed.classic.count)")
                    .font(.system(size: 14, weight: .bold)).foregroundColor(Palette.muted)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Breed.classic, id: \.id) { b in ownedTile(b, count: 1) }
            }
        }
    }

    private var christmasSection: some View {
        let s = store.series
        let found = store.foundInSeries
        return card {
            HStack {
                HStack(spacing: 6) {
                    SnowflakeMark(size: 15)
                    Text(s.name).font(.system(size: 18, weight: .heavy))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Odds") { showOdds = true }
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(Palette.link)
                    .frame(minHeight: 44)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(found) of \(s.designs.count) found").font(.system(size: 14, weight: .heavy))
                    Spacer()
                    Text("Free boxes until Jan 6").font(.system(size: 14, weight: .bold)).foregroundColor(Palette.muted)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.track)
                        Capsule().fill(Palette.red)
                            .frame(width: geo.size.width * CGFloat(found) / CGFloat(max(1, s.designs.count)))
                    }
                }
                .frame(height: 10)
                .accessibilityElement()
                .accessibilityLabel("Christmas Series progress")
                .accessibilityValue("\(found) of \(s.designs.count)")
                HStack(spacing: 8) {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: 0xE9B949))
                        .accessibilityHidden(true)
                    (Text("Bonus box: ").bold() + Text("get the same cat 3 times"))
                        .font(.system(size: 13))
                        .foregroundColor(Palette.body)
                }
            }
            .padding(.top, -6)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(s.designs, id: \.self) { id in
                    if let b = Catalog.breed(id) {
                        let n = store.count(id)
                        if n > 0 {
                            ownedTile(store.look(id), count: n, bonusDots: true)
                        } else if id == s.secret {
                            secretTile
                        } else {
                            missingTile(b)
                        }
                    }
                }
            }
        }
    }

    /// paid series once their sale has started (or the player already has some), newest first
    private var paidShown: [Series] {
        Catalog.paid.reversed().filter { s in
            SaleSchedule.showsEverySeries || schedule.hasStarted(s) || store.found(in: s) > 0 || store.unopened(s) > 0
        }
    }

    private func paidSection(_ s: Series) -> some View {
        let found = store.found(in: s)
        return card {
            HStack {
                HStack(spacing: 6) {
                    SeriesMark(series: s, size: 15)
                    Text(s.name).font(.system(size: 18, weight: .heavy))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Odds") { oddsSeries = s.id }
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(Palette.link)
                    .frame(minHeight: 44)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(found) of \(s.designs.count) found").font(.system(size: 14, weight: .heavy))
                    Spacer()
                    if SaleSchedule.showsEverySeries || schedule.isOnSale(s) {
                        Button(action: onShop) {
                            Text("Get boxes").font(.system(size: 14, weight: .heavy)).foregroundColor(s.accent)
                        }
                        .frame(minHeight: 32)
                    }
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.track)
                        Capsule().fill(s.gradient)
                            .frame(width: geo.size.width * CGFloat(found) / CGFloat(max(1, s.designs.count)))
                    }
                }
                .frame(height: 10)
                .accessibilityElement()
                .accessibilityLabel("\(s.name) progress")
                .accessibilityValue("\(found) of \(s.designs.count)")
            }
            .padding(.top, -6)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(s.designs, id: \.self) { id in
                    if let b = Catalog.breed(id) {
                        let n = store.count(id)
                        if n > 0 {
                            ownedTile(store.look(id), count: n, bonusDots: true)
                        } else if id == s.secret {
                            secretTile
                        } else {
                            missingTile(b)
                        }
                    }
                }
            }
        }
    }

    private func ownedTile(_ b: Breed, count: Int, bonusDots: Bool = false) -> some View {
        Button { if store.hasLooks(b.id) { looksOf = b.id } else { onPet(b.id) } } label: {
            VStack(spacing: 4) {
                CatThumb(breed: b, side: 78)
                Text(b.name)
                    .font(.system(size: 13, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if bonusDots {
                    // copies towards the next bonus box (3rd, 6th … copy gives one)
                    let filled = count % 3 == 0 ? 3 : count % 3
                    HStack(spacing: 3) {
                        ForEach(0..<3, id: \.self) { i in
                            Circle().fill(i < filled ? Color(hex: 0xE9B949) : Palette.track).frame(width: 7, height: 7)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: 8, leading: 4, bottom: 10, trailing: 4))
            .background(RoundedRectangle(cornerRadius: 18).fill(Palette.tile))
            .overlay(alignment: .topLeading) {
                if let m = wornMagic(b.id) {
                    MagicIcon(magic: m, side: 20)
                        .padding(4)
                        .background(Circle().fill(Palette.card))
                        .padding(5)
                }
            }
            .overlay(alignment: .topTrailing) {
                if count > 1 {
                    Text("×\(count)")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(Palette.cream)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Capsule().fill(Palette.ink))
                        .padding(6)
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundColor(Palette.ink)
        .accessibilityLabel((store.hasLooks(b.id) ? "\(b.name), \(count) looks" : "Pet \(b.name)") + (count > 1 ? ", you have \(count)" : "")
                            + (bonusDots && count % 3 != 0 ? ", \(3 - count % 3) more for a bonus box" : "")
                            + (wornMagic(b.id).map { ", wears \($0.name)" } ?? ""))
    }

    private func missingTile(_ b: Breed) -> some View {
        VStack(spacing: 4) {
            CatThumb(breed: b, silhouette: true, side: 74)
            Text(b.name)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets(top: 8, leading: 4, bottom: 10, trailing: 4))
        .background(RoundedRectangle(cornerRadius: 18).fill(Palette.missingBg))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.missingBorder, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(b.name), not found yet")
    }

    private var secretTile: some View {
        VStack(spacing: 4) {
            Text("?")
                .font(.system(size: 46, weight: .heavy))
                .foregroundColor(Palette.secretInk)
                .frame(height: 74)
            Text("Secret · 1/72")
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(Palette.secretLabel)
        }
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets(top: 8, leading: 4, bottom: 10, trailing: 4))
        .background(RoundedRectangle(cornerRadius: 18).fill(Palette.secretBg))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.secretBorder, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Secret cat, 1 in 72, not found yet")
    }
}


// MARK: - One cat's looks (every copy of it the player has)

/// Opened from My cats for a cat the player has more than once: each copy has its own colour.
/// Tapping one goes back to petting with that look, which stays until another copy of the cat comes.
struct CopiesView: View {
    @ObservedObject var store: CollectionStore
    let id: String
    var onPick: (Int) -> Void
    var onClose: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    private var base: Breed { Catalog.breed(id) ?? Breed.classic[0] }
    private var count: Int { store.count(id) }
    private var current: Int { store.data.currentCopy(id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Button(action: onClose) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Palette.tile).shadow(color: Palette.ink.opacity(0.08), radius: 5, y: 3))
                    }
                    .accessibilityLabel("Back to My cats")
                    VStack(alignment: .leading, spacing: 0) {
                        Text(base.name)
                            .font(.system(size: 30, weight: .heavy))
                            .accessibilityAddTraits(.isHeader)
                        Text("\(count) looks · tap one to pet it")
                            .font(.system(size: 14))
                            .foregroundColor(Palette.muted)
                    }
                    Spacer()
                }
                .padding(.horizontal, 4)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(1...max(1, count), id: \.self) { n in
                        let on = n == current
                        let rarity = n > 1 ? CopyRarity(copy: n) : nil
                        // the rarity shows only in the frame; the label is the look's colour name
                        let tierColor = rarity.map { Color(hex: $0.color) } ?? Palette.muted
                        let title = n > 1 ? CopyVariants.name(id, copy: n) ?? "Look \(n)" : "Original"
                        // VoiceOver can't see the frame colour, so it still hears the rarity
                        let tierSpoken = rarity.map { $0 > .common ? ", \($0.title)" : "" } ?? ""
                        Button { onPick(n) } label: {
                            VStack(spacing: 2) {
                                CatThumb(breed: base.copy(n), side: 90)
                                Text(title)
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundColor(n > 1 ? Palette.ink : Palette.muted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 18).fill(Palette.tile))
                                .overlay(RoundedRectangle(cornerRadius: 18)
                                    .strokeBorder(on ? Palette.red : rarity == nil || rarity == .common ? .clear : tierColor.opacity(0.7),
                                                  lineWidth: on ? 3 : 2))
                                .overlay(alignment: .topTrailing) {
                                    if on {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 20))
                                            .foregroundColor(Palette.red)
                                            .padding(6)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(base.name), \(title) look\(tierSpoken)" + (on ? ", showing now" : ""))
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 24).fill(Palette.card))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
    }
}
