import SwiftUI
import StoreKit
import Combine

// MARK: - Boxes tab of the store (paid series: single boxes and a weekly pass each)

struct ShopView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var shop = Shop.shared
    @ObservedObject var schedule = SaleSchedule.shared
    /// a box of this series is ready to open (just bought, or already waiting)
    var onOpenBox: (Series) -> Void
    /// open on this series' tab (the "New series" pop-up), with its pass details when `startWithPass` is true
    var startSeries: Series? = nil
    var startWithPass = false

    @State private var selectedID: String?
    @State private var showPass = false
    @State private var showOdds = false
    @State private var manage = false

    /// the series on sale now (every series in Debug builds), newest first
    private var onSale: [Series] { schedule.shopSeries().reversed() }
    private var series: Series? { onSale.first { $0.id == selectedID } ?? onSale.first }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(waitingSeries, id: \.id) { s in waitingCard(s) }
                if onSale.count > 1 { tabs }
                if let series {
                    if !schedule.isOnSale(series) {
                        Text("Preview (Debug build only): \(series.name) isn't on sale yet. Set its start date in series_sales.")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.muted)
                            .multilineTextAlignment(.center)
                    }
                    hero(series)
                    if let p = shop.passState(series) {
                        passOn(p, series)
                        boxCard(series, subtitle: "Can't wait? Get one more now")
                    } else {
                        boxCard(series, subtitle: "1 random cat from \(series.name)")
                        passCard(series)
                    }
                    HStack {
                        Button("Odds") { showOdds = true }
                        Spacer()
                        Button("Restore purchases") { Task { await shop.restore() } }
                    }
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(Palette.link)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 6)
                    Text("Each box holds 1 of 6 cats. Regular cats \(series.percent(series.basics[0])) each, secret cat 1 in 72. Never the same cat twice in a row.")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                } else {
                    closed
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
        .disabled(shop.busy)
        .overlay { if shop.busy { ProgressView().controlSize(.large) } }
        .sheet(isPresented: $showPass) {
            if let series {
                PassSheet(shop: shop, series: series) { bought in
                    showPass = false
                    if bought { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { onOpenBox(series) } }
                }
            }
        }
        .sheet(isPresented: $showOdds) { if let series { OddsSheet(store: store, series: series) } }
        .manageSubscriptionsSheet(isPresented: $manage)
        .alert("Store", isPresented: Binding(get: { shop.notice != nil }, set: { if !$0 { shop.notice = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shop.notice ?? "")
        }
        .onAppear {
            if let startSeries, selectedID == nil { selectedID = startSeries.id }
            if startWithPass { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showPass = true } }
        }
        .task {
            store.markShopSeen(onSale)
            await schedule.refresh()
            store.markShopSeen(onSale)
            await shop.refresh()
        }
        // the pass's next daily box drops while the shop is open
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
            Task { await shop.refreshPass() }
        }
    }

    // MARK: Parts

    /// series with boxes ready to open: the free ones first, then the paid ones
    private var waitingSeries: [Series] { ([Catalog.boxSeries] + Catalog.paid).filter { store.unopened($0) > 0 } }

    private func waitingCard(_ s: Series) -> some View {
        let n = store.unopened(s)
        let name = s.paid?.boxName ?? "Christmas box"
        return Button { onOpenBox(s) } label: {
            HStack(spacing: 12) {
                BoxArtView(side: 48, series: s).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(n == 1 ? "1 \(name) waiting" : "\(n) \(name)es waiting")
                        .font(.system(size: 16, weight: .heavy)).foregroundColor(Palette.ink)
                    Text("Ready to unwrap").font(.system(size: 13)).foregroundColor(Palette.muted)
                }
                Spacer(minLength: 8)
                Text("Open")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(Palette.red))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open: \(n) \(name)\(n == 1 ? "" : "es") waiting")
    }

    /// one tab per series on sale
    private var tabs: some View {
        HStack(spacing: 6) {
            ForEach(onSale, id: \.id) { s in
                let on = s.id == series?.id
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { selectedID = s.id }
                } label: {
                    HStack(spacing: 6) {
                        SeriesMark(series: s, size: 12)
                        Text(s.name).font(.system(size: 15, weight: .heavy))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundColor(on ? .white : Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background(Capsule().fill(on ? AnyShapeStyle(s.gradient) : AnyShapeStyle(Color.clear)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(s.name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Palette.chip))
    }

    private var closed: some View {
        VStack(spacing: 10) {
            Image(systemName: "bag").font(.system(size: 40, weight: .semibold)).foregroundColor(Palette.muted)
            Text("No boxes on sale right now").font(.system(size: 18, weight: .heavy))
            Text("New cats are on their way. Check back soon!").font(.system(size: 14)).foregroundColor(Palette.muted)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 60)
        .frame(maxWidth: .infinity)
    }

    private func hero(_ series: Series) -> some View {
        let found = store.found(in: series)
        return VStack(spacing: 4) {
            Image(series.paid?.boxArt ?? "glow_box")
                .resizable().scaledToFit()
                .frame(width: 150, height: 150)
                .modifier(Wobble(degrees: 3, period: 1.8))
                .accessibilityHidden(true)
            Text(series.name)
                .font(.system(size: 26, weight: .heavy))
                .foregroundColor(Color(hex: 0x2B2430))
            Text(found == 0 ? series.paid?.tagline ?? "" : "\(found) of 6 found")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Color(hex: 0x4A2C2A))
            SeriesCardView(store: store, series: series)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.55)))
                .environment(\.colorScheme, .light)
                .padding(.top, 8)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 26).fill(series.scene))
    }

    private func boxCard(_ series: Series, subtitle: String) -> some View {
        let name = series.paid?.boxName ?? "box"
        // the whole card buys the box, not just the price
        return Button {
            Task { if await shop.buyBox(series) { onOpenBox(series) } }
        } label: {
            HStack(spacing: 12) {
                Image(series.paid?.boxArt ?? "glow_box").resizable().scaledToFit().frame(width: 56, height: 56).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("1 \(name)").font(.system(size: 17, weight: .heavy)).foregroundColor(Palette.ink)
                    Text(subtitle).font(.system(size: 13)).foregroundColor(Palette.muted)
                }
                Spacer(minLength: 8)
                priceLabel(shop.boxPrice(series), series, fill: AnyShapeStyle(Palette.red))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .disabled(shop.availability(series) == .loading)
        .accessibilityLabel(shop.availability(series) == .ready ? "Buy 1 \(name) for \(shop.boxPrice(series))" : "\(name) not available yet")
    }

    private func passCard(_ series: Series) -> some View {
        let passName = series.paid?.passName ?? "Pass"
        return Button { showPass = true } label: {
            HStack(spacing: 12) {
                Image(series.paid?.stackArt ?? "glow_box_stack").resizable().scaledToFit().frame(width: 60, height: 60).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(passName).font(.system(size: 17, weight: .heavy)).foregroundColor(Palette.ink)
                    Text("A box every day for a week").font(.system(size: 13)).foregroundColor(Palette.muted)
                    Text("7 boxes for \(shop.passPrice(series))").font(.system(size: 13)).foregroundColor(Palette.muted)
                }
                Spacer(minLength: 8)
                priceLabel("\(shop.passPrice(series))/wk", series, fill: AnyShapeStyle(series.gradient))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(series.gradient, lineWidth: 2.5))
            .overlay(alignment: .topTrailing) {
                Text("BEST VALUE")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(series.accent))
                    .offset(x: -14, y: -9)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(passName), a box every day for a week, \(shop.passPrice(series)) a week")
    }

    /// The price button: a spinner while the App Store answers, grey "Not available" if it doesn't
    /// have the products (tapping it then explains why).
    @ViewBuilder
    private func priceLabel(_ price: String, _ series: Series, fill: AnyShapeStyle) -> some View {
        let state = shop.availability(series)
        Group {
            switch state {
            case .loading:
                ProgressView().tint(.white)
            case .ready:
                Text(price)
            case .unavailable:
                Text("Not available")
            }
        }
        .font(.system(size: 16, weight: .heavy))
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .frame(minWidth: 72, minHeight: 44)
        .background(Capsule().fill(state == .unavailable ? AnyShapeStyle(Color.gray.opacity(0.55)) : fill))
    }

    private func passOn(_ p: Shop.PassState, _ series: Series) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(series.paid?.stackArt ?? "glow_box_stack").resizable().scaledToFit().frame(width: 48, height: 48).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(series.paid?.passName ?? "Pass") is on").font(.system(size: 17, weight: .heavy))
                    Text("Day \(p.given) of 7" + (store.unopened(series) > 0 ? " · today's box is waiting" : ""))
                        .font(.system(size: 13)).foregroundColor(Palette.muted)
                }
            }
            HStack(spacing: 5) {
                ForEach(0..<Shop.boxesPerPass, id: \.self) { i in
                    Capsule().fill(i < p.given ? AnyShapeStyle(series.gradient) : AnyShapeStyle(Palette.track))
                        .frame(height: 6)
                }
            }
            .accessibilityHidden(true)
            HStack {
                Text(nextLine(p)).font(.system(size: 12)).foregroundColor(Palette.muted)
                Spacer()
                Button("Manage") { manage = true }
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(series.accent)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(series.gradient, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }

    private func nextLine(_ p: Shop.PassState) -> String {
        if let next = p.nextBox {
            let mins = max(1, Int(next.timeIntervalSinceNow / 60))
            return "Next box in " + (mins >= 60 ? "\(mins / 60) h \(mins % 60) min" : "\(mins) min")
        }
        let date = p.expires.formatted(date: .abbreviated, time: .omitted)
        return p.willRenew ? "Renews \(date)" : "Ends \(date)"
    }
}

// MARK: - Pass details (what Apple asks to show before subscribing)

struct PassSheet: View {
    @ObservedObject var shop: Shop
    var series: Series
    var onDone: (_ bought: Bool) -> Void

    var body: some View {
        let name = series.paid?.passName ?? "Pass"
        let state = shop.availability(series)
        VStack(spacing: 12) {
            Image(series.paid?.stackArt ?? "glow_box_stack").resizable().scaledToFit().frame(width: 150, height: 150)
                .accessibilityHidden(true)
                .padding(.top, 18)
            Text(name).font(.system(size: 28, weight: .heavy)).accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(shop.passPrice(series)) / week").font(.system(size: 18, weight: .heavy)).foregroundColor(series.accent)
                Text("about \(shop.pricePerPassBox(series)) a box").font(.system(size: 13)).foregroundColor(Palette.muted)
            }
            VStack(alignment: .leading, spacing: 10) {
                check("1 \(series.paid?.boxName ?? "box") every day for 7 days")
                check("Missed a day? Your boxes wait for you")
                check("Same odds as single boxes")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Button {
                Task { onDone(await shop.buyPass(series)) }
            } label: {
                Text(state == .unavailable ? "Not available yet" : "Start \(name)")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Capsule().fill(state == .unavailable
                                               ? AnyShapeStyle(Color.gray.opacity(0.55)) : AnyShapeStyle(series.gradient)))
            }
            .disabled(shop.busy || state == .loading)

            Text("Renews every week for \(shop.passPrice(series)) until you cancel. Cancel any time in Settings › Apple ID › Subscriptions, at least 24 hours before it renews. Payment is charged to your Apple ID.")
                .font(.system(size: 11))
                .foregroundColor(Palette.muted)
                .multilineTextAlignment(.center)
            HStack(spacing: 6) {
                Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Text("·")
                Link("Privacy", destination: URL(string: "https://alinasaienko.github.io/PetTheCat/")!)
                Text("·")
                Button("Restore") { Task { await shop.restore() } }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(Palette.link)
            Spacer(minLength: 0)
        }
        .foregroundColor(Palette.ink)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .background(Palette.card.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func check(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(series.accent).accessibilityHidden(true)
            Text(text).font(.system(size: 15))
        }
    }
}

// MARK: - Home screen button: a shopping bag with cat ears

struct ShopBagIcon: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        var path = Path()
        // bag body with two cat ears on top
        path.move(to: p(0.18, 0.30))
        path.addLine(to: p(0.22, 0.10))
        path.addLine(to: p(0.38, 0.28))
        path.addLine(to: p(0.62, 0.28))
        path.addLine(to: p(0.78, 0.10))
        path.addLine(to: p(0.82, 0.30))
        path.addLine(to: p(0.86, 0.86))
        path.addQuadCurve(to: p(0.78, 0.94), control: p(0.86, 0.94))
        path.addLine(to: p(0.22, 0.94))
        path.addQuadCurve(to: p(0.14, 0.86), control: p(0.14, 0.94))
        path.closeSubpath()
        // handle smile
        path.move(to: p(0.36, 0.48))
        path.addQuadCurve(to: p(0.64, 0.48), control: p(0.50, 0.70))
        return path
    }
}

// MARK: - "New series" pop-up (shown once per paid series, on the home screen)

/// A small version of the box shop: the new series, its cats, and both prices.
/// The box can be bought right here; the pass opens the shop's pass details (Apple wants those shown first).
struct SeriesIntroView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var shop = Shop.shared
    var series: Series
    /// a box was bought: close and offer to open it
    var onBought: () -> Void
    /// open the full shop (with the pass details when `pass` is true)
    var onShop: (_ pass: Bool) -> Void
    var onClose: () -> Void

    var body: some View {
        ZStack {
            Palette.dim
                .ignoresSafeArea()
                .onTapGesture { if !shop.busy { onClose() } }
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(series.scene)
                    BoxArtView(side: 150, series: series)
                        .modifier(Wobble(degrees: 4, period: 1.6))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Text("NEW")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(series.accent))
                        .padding(12)
                }
                .frame(height: 170)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .accessibilityHidden(true)

                Text("New: \(series.name)")
                    .font(.system(size: 26, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .foregroundColor(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(series.paid?.tagline ?? "")
                    .font(.system(size: 15))
                    .foregroundColor(Palette.muted)
                    .padding(.top, -6)

                SeriesCardView(store: store, series: series)
                    .padding(.vertical, 2)

                boxRow
                passRow

                HStack {
                    Button(action: onClose) {
                        Text("Not now").font(.system(size: 16, weight: .heavy)).foregroundColor(Palette.body)
                            .frame(minHeight: 44).padding(.horizontal, 10)
                    }
                    Spacer()
                    Button { onShop(false) } label: {
                        Text("Store").font(.system(size: 14, weight: .bold)).foregroundColor(Palette.link)
                            .frame(minHeight: 44).padding(.horizontal, 10)
                    }
                }
                .padding(.horizontal, 6)
            }
            .padding(EdgeInsets(top: 14, leading: 14, bottom: 12, trailing: 14))
            .background(RoundedRectangle(cornerRadius: 28).fill(Palette.card).shadow(color: Color.black.opacity(0.35), radius: 25, y: 20))
            .padding(.horizontal, 16)
            .disabled(shop.busy)
            .overlay { if shop.busy { ProgressView().controlSize(.large) } }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .alert("Store", isPresented: Binding(get: { shop.notice != nil }, set: { if !$0 { shop.notice = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shop.notice ?? "")
        }
    }

    private var boxRow: some View {
        let name = series.paid?.boxName ?? "box"
        return Button {
            Task { if await shop.buyBox(series) { onBought() } }
        } label: {
            HStack(spacing: 10) {
                Image(series.paid?.boxArt ?? "glow_box").resizable().scaledToFit().frame(width: 44, height: 44).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("1 \(name)").font(.system(size: 16, weight: .heavy)).foregroundColor(Palette.ink)
                    Text("1 random cat").font(.system(size: 12)).foregroundColor(Palette.muted)
                }
                Spacer(minLength: 8)
                price(shop.boxPrice(series), fill: AnyShapeStyle(Palette.red))
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 16).fill(Palette.chip))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(shop.availability(series) == .loading)
        .accessibilityLabel(shop.availability(series) == .ready ? "Buy 1 \(name) for \(shop.boxPrice(series))" : "\(name) not available yet")
    }

    private var passRow: some View {
        let passName = series.paid?.passName ?? "Pass"
        return Button { onShop(true) } label: {
            HStack(spacing: 10) {
                Image(series.paid?.stackArt ?? "glow_box_stack").resizable().scaledToFit().frame(width: 44, height: 44).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(passName).font(.system(size: 16, weight: .heavy)).foregroundColor(Palette.ink)
                    Text("A box every day for a week").font(.system(size: 12)).foregroundColor(Palette.muted)
                }
                Spacer(minLength: 8)
                price("\(shop.passPrice(series))/wk", fill: AnyShapeStyle(series.gradient))
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 16).fill(Palette.chip))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(series.gradient, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(passName), a box every day for a week, \(shop.passPrice(series)) a week")
    }

    @ViewBuilder
    private func price(_ text: String, fill: AnyShapeStyle) -> some View {
        let state = shop.availability(series)
        Group {
            switch state {
            case .loading: ProgressView().tint(.white)
            case .ready: Text(text)
            case .unavailable: Text("Not available")
            }
        }
        .font(.system(size: 15, weight: .heavy))
        .foregroundColor(.white)
        .padding(.horizontal, 14)
        .frame(minWidth: 68, minHeight: 40)
        .background(Capsule().fill(state == .unavailable ? AnyShapeStyle(Color.gray.opacity(0.55)) : fill))
    }
}

// MARK: - Pet Magic (stage A of the item shop design)
//
// Magic is what flies out of the fur while a cat is petted. It's bought once with treats and works on
// every cat; each cat wears one at a time (Glow Fluff cats wear their own glow until another is picked).
// Treats come from the daily visit, purring, boxes, new cats, the Glow Pass, or packs (Treats in Catalog.swift).

/// The treat: a little fish.
struct TreatIcon: View {
    var width: CGFloat = 20
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 30
            var body = Path()
            body.move(to: CGPoint(x: 2 * k, y: 10 * k))
            body.addQuadCurve(to: CGPoint(x: 22 * k, y: 10 * k), control: CGPoint(x: 12 * k, y: -2 * k))
            body.addQuadCurve(to: CGPoint(x: 2 * k, y: 10 * k), control: CGPoint(x: 12 * k, y: 22 * k))
            var tail = Path()
            tail.move(to: CGPoint(x: 21 * k, y: 10 * k))
            tail.addLine(to: CGPoint(x: 29 * k, y: 4 * k))
            tail.addLine(to: CGPoint(x: 29 * k, y: 16 * k))
            tail.closeSubpath()
            ctx.fill(body, with: .color(Color(hex: 0xF29A6B)))
            ctx.fill(tail, with: .color(Color(hex: 0xF29A6B)))
            ctx.fill(Path(ellipseIn: CGRect(x: 6.5 * k, y: 7.5 * k, width: 3.2 * k, height: 3.2 * k)), with: .color(Color(hex: 0x2B2230)))
        }
        .frame(width: width, height: width * 2 / 3)
        .accessibilityHidden(true)
    }
}

/// A magic flying out of a cat, on a loop (shop hero and picker). Still with Reduce Motion.
struct MagicStage: View {
    let cat: Breed
    let magic: Magic?
    var height: CGFloat = 250
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let magic, magic.backdrop {
                TimelineView(.animation(paused: reduceMotion)) { tl in
                    Canvas { ctx, size in
                        let t = reduceMotion ? 0.9 : tl.date.timeIntervalSinceReferenceDate
                        // the preview shows a new colour mix every few seconds
                        let mix = AuroraSky.palettes[Int(t / 5) % AuroraSky.palettes.count]
                        AuroraSky.draw(in: ctx, size: size, time: t, strength: 1, colors: mix)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .allowsHitTesting(false)
            }
            CatThumb(breed: cat, side: height * 0.82)
                .frame(maxHeight: .infinity, alignment: .bottom)
            if let magic {
                TimelineView(.animation(paused: reduceMotion)) { tl in
                    Canvas { ctx, size in
                        let t = reduceMotion ? 0.9 : tl.date.timeIntervalSinceReferenceDate
                        PetSparkle.draw(PetSparkle.preview(magic, time: t, in: size), in: ctx)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(magic.map { "\(cat.name) with \($0.name)" } ?? "\(cat.name), no magic")
    }
}

/// One magic in a grid: its picture, name and a status line.
struct MagicTile: View {
    let title: String
    let magic: Magic?
    let status: String
    var statusColor: Color = Palette.muted
    var selected = false
    var dark = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                if let magic {
                    MagicIcon(magic: magic, side: 40)
                } else {
                    Image(systemName: "nosign")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(Palette.muted)
                        .frame(width: 40, height: 40)
                }
                Text(title)
                    .font(.system(size: 13, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .foregroundColor(dark ? .white : Palette.ink)
                if !status.isEmpty {
                    Text(status)
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 104)
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 20).fill(dark ? Palette.plum : Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20)
                .strokeBorder(selected ? Palette.red : Palette.outlineButton.opacity(0.6), lineWidth: selected ? 2.5 : 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title + (status.isEmpty ? "" : ", \(status)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The treats balance as a chip; tapping it opens the Treats page.
struct TreatsChip: View {
    let treats: Int
    var showPlus = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                TreatIcon(width: 20)
                Text("\(treats)").font(.system(size: 15, weight: .heavy)).monospacedDigit()
                if showPlus {
                    Image(systemName: "plus").font(.system(size: 12, weight: .black)).foregroundColor(Palette.red)
                }
            }
            .foregroundColor(Palette.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Capsule().fill(Palette.card))
            .overlay(Capsule().strokeBorder(Palette.outlineButton, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(treats) treats, get more")
    }
}

// MARK: Magic tab of the store

struct MagicShopView: View {
    @ObservedObject var store: CollectionStore
    let cat: Breed
    /// opens the Treats tab (not enough treats)
    var onTreats: () -> Void

    @ObservedObject var schedule = SaleSchedule.shared
    @State private var filter = "All"
    @State private var selectedID = "stars"

    /// Wild Cubs and Onesie Club magic waits until their boxes are on sale (magic already bought stays)
    private func available(_ m: Magic) -> Bool {
        guard let sid = m.series else { return true }
        return store.ownsMagic(m) || schedule.shopSeries().contains { $0.id == sid }
    }
    private var forSale: [Magic] { Magic.all.filter(available) }
    private var themes: [String] { Magic.themes.filter { t in forSale.contains { $0.theme == t } } }
    private var shown: [Magic] { filter == "All" ? forSale : forSale.filter { $0.theme == filter } }
    private var selected: Magic { Magic.by(selectedID) ?? Magic.all[0] }
    private var wornHere: String? { store.wornMagicID(cat.id) }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ZStack(alignment: .topLeading) {
                    MagicStage(cat: cat, magic: selected, height: 190)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 28).fill(Palette.card))
                    Text(wornHere == selected.id ? "\(selected.name) · on \(cat.name)" : "\(selected.name) · preview")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(Palette.ink.opacity(0.85)))
                        .padding(14)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(["All"] + themes, id: \.self) { f in
                            Button(f) { filter = f }
                                .font(.system(size: 14, weight: f == filter ? .heavy : .bold))
                                .foregroundColor(f == filter ? Palette.cream : Palette.ink)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .background(Capsule().fill(f == filter ? Palette.ink : Palette.card))
                                .overlay(Capsule().strokeBorder(Palette.outlineButton, lineWidth: f == filter ? 0 : 1.2))
                                .accessibilityAddTraits(f == filter ? .isSelected : [])
                        }
                    }
                }
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(shown) { m in
                        MagicTile(title: m.name, magic: m, status: status(m),
                                  statusColor: wornHere == m.id ? Palette.red : m.rare ? Palette.gold : Palette.muted,
                                  selected: m.id == selectedID, dark: m.rare) {
                            selectedID = m.id
                            Purr.shared.playMagic(m.sound)   // a taste of its sound
                        }
                    }
                }
                MagicRoomNote(store: store, cat: cat, pickingRoom: false)
                Text("Bought magic works on every cat, from every series. Prices are in treats: earn them by visiting every day, petting, opening boxes and finding new cats.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionButton.modifier(StoreBottomBar()) }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
        .onAppear {
            if let w = wornHere, Magic.by(w) != nil { selectedID = w }
        }
    }

    private func status(_ m: Magic) -> String {
        if wornHere == m.id { return "Wearing" }
        if store.ownsMagic(m) { return m.price == 0 ? "Free" : "Owned" }
        return m.rare ? "Rare · \(m.price)" : "\(m.price) treats"
    }

    private var actionButton: some View {
        let m = selected
        let owned = store.ownsMagic(m)
        let short = max(0, m.price - store.treats)
        let title: String
        if !owned {
            title = short > 0 ? "Get \(m.name) · \(short) more treats needed" : "Get \(m.name) · \(m.price)"
        } else {
            title = wornHere == m.id ? "\(cat.name) wears \(m.name)" : "Use \(m.name) on \(cat.name)"
        }
        return Button {
            if !owned {
                if short > 0 { onTreats(); return }
                if store.buy(m) { store.wear(m.id, on: [cat.id]) }
            } else {
                store.wear(m.id, on: [cat.id])
            }
        } label: {
            Text(title)
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Palette.red.opacity(owned && wornHere == m.id ? 0.45 : 1)))
        }
        .disabled(owned && wornHere == m.id)
    }
}

// MARK: Treats tab of the store: daily visit, how to earn, packs

struct TreatsView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var shop = Shop.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                daily
                Text("Earn for free").font(.system(size: 18, weight: .heavy)).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    earnRow("hand.draw", "Pet your cats", "1 for every purring minute, up to \(Treats.petCapPerDay) a day (\(store.petTreatsToday) today)", "+1")
                    earnRow("shippingbox", "Open a box", "Any box, free or paid", "+\(Treats.perBox)")
                    earnRow("star", "Find a new cat", "The first time you get each cat", "+\(Treats.perNewCat)")
                    earnRow("bag", "Glow Pass", "Extra treats with each daily visit while it's on", "+\(Treats.passPerDay)", last: true)
                }
                Text("Get more").font(.system(size: 18, weight: .heavy)).accessibilityAddTraits(.isHeader)
                HStack(spacing: 10) {
                    ForEach(Array(Treats.packs.enumerated()), id: \.offset) { i, pack in packTile(i, pack.id, pack.amount) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
        .disabled(shop.busy)
        .overlay { if shop.busy { ProgressView().controlSize(.large) } }
        .alert("Treats", isPresented: Binding(get: { shop.notice != nil }, set: { if !$0 { shop.notice = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(shop.notice ?? "") }
        .task { await shop.refresh() }
    }

    private var daily: some View {
        let visit = store.dailyVisit()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Daily visit").font(.system(size: 16, weight: .heavy))
                Spacer()
                Text("Day \(visit.day) of 7").font(.system(size: 13, weight: .bold)).foregroundColor(Palette.muted)
            }
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let done = i < visit.day - 1 || (i == visit.day - 1 && visit.collected)
                    let today = i == visit.day - 1 && !visit.collected
                    Text("\(Treats.streak[i])")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(done ? .white : today ? Palette.red : i == 6 ? Palette.gold : Palette.muted)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(RoundedRectangle(cornerRadius: 12).fill(done ? Palette.red : i == 6 ? Palette.plum : Palette.tile))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(today ? Palette.red : .clear, lineWidth: 2))
                        .accessibilityLabel("Day \(i + 1): \(Treats.streak[i]) treats" + (done ? ", collected" : today ? ", today" : ""))
                }
            }
            Button {
                store.collectDaily(passActive: !shop.passStates.isEmpty)
            } label: {
                Text(visit.collected ? "Come back tomorrow for \(Treats.streak[visit.day % 7])" : "Collect \(Treats.streak[visit.day - 1]) treats")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Capsule().fill(Palette.red.opacity(visit.collected ? 0.45 : 1)))
            }
            .disabled(visit.collected)
            Text("Miss a day and the week starts again.").font(.system(size: 12)).foregroundColor(Palette.muted)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22).fill(Palette.card))
    }

    private func earnRow(_ icon: String, _ title: String, _ detail: String, _ amount: String, last: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Palette.red)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.tile))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 15, weight: .heavy))
                Text(detail).font(.system(size: 12, weight: .semibold)).foregroundColor(Palette.muted)
            }
            Spacer()
            Text(amount).font(.system(size: 15, weight: .heavy)).foregroundColor(Color(hex: 0xB5562A))
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(Palette.divider).frame(height: 1) } }
        .accessibilityElement(children: .combine)
    }

    private func packTile(_ i: Int, _ id: String, _ amount: Int) -> some View {
        let popular = i == 1
        let fallback = ["€0.99", "€4.99", "€9.99"][min(i, 2)]
        return Button {
            Task { _ = await shop.buyTreats(id) }
        } label: {
            VStack(spacing: 4) {
                Text(popular ? "Popular" : i == 2 ? "Best value" : " ")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(popular ? Palette.gold : Palette.muted)
                TreatIcon(width: 22)
                Text("\(amount)").font(.system(size: 20, weight: .heavy)).monospacedDigit()
                Text(shop.treatPack(id)?.displayPrice ?? fallback)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundColor(popular ? Palette.gold : Palette.muted)
            }
            .foregroundColor(popular ? .white : Palette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 20).fill(popular ? Palette.plum : Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Palette.outlineButton.opacity(popular ? 0 : 0.6), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(amount) treats for \(shop.treatPack(id)?.displayPrice ?? fallback)")
    }
}

// MARK: - Cozy Corner: rooms and things in them

/// Where each spot's item stands around the cat, in the same space the cat is drawn in (CatArt placement .room).
/// Fixed places (Alina, 2026-12-26): the bed under the cat; the wall thing high up, just under the top buttons;
/// the climber at the left edge behind the cat; the toy in the front left corner and the floor thing in the front
/// right corner, both just above the cat picker and drawn in front of the bed, so they are always fully seen.
enum CozyLayout {
    /// Where an item goes on a screen of this size.
    static func frame(_ item: CozyItem, in size: CGSize) -> CGRect {
        let (u, floorY) = CatArt.roomFrame(size)
        let w = size.width, h = size.height, mid = w / 2
        if item.spot == .bed {
            // a bed is placed so the cat sits down in it: its seat line is on the cat's floor line
            let b = self.bed(item)
            let fw = b.width * u, fh = fw / item.aspect
            return CGRect(x: mid - b.cx * fw, y: floorY - b.seat * fh, width: fw, height: fh)
        }
        // the cat's ear tips are about 0.97 u above its floor line
        let catTop = floorY - 0.97 * u
        // front things stand on this line, just above the cat picker
        let front = h * 0.87
        // the largest width and height an item may take, and where it stands
        var fw: CGFloat = 0, fh: CGFloat = 0
        func fit(_ maxW: CGFloat, _ maxH: CGFloat) {
            fw = maxW; fh = fw / item.aspect
            if fh > maxH { fh = maxH; fw = fh * item.aspect }
        }
        switch item.spot {
        case .wall:
            // high up, just under the top buttons and the hint, never down to the cat's ears
            let top = h * 0.135, bottom = min(h * 0.29, catTop - 0.012 * h)
            fit(w * 0.60, bottom - top)
            return CGRect(x: mid - fw / 2, y: top, width: fw, height: fh)
        case .climb:
            // at the left edge, a little farther back than the cat, standing on the room's floor (the low tunnel
            // is wider, so it isn't tiny)
            fit(w * (item.aspect > 1.3 ? 0.40 : 0.32), h * 0.34)
            return CGRect(x: 0.01 * w, y: floorY - 0.12 * u - fh, width: fw, height: fh)
        case .floor:
            fit(w * 0.28, h * 0.13)
            return CGRect(x: w * 0.97 - fw, y: front - fh, width: fw, height: fh)
        case .toy:
            // a bag or a ball tower is something a cat could climb into, so it is bigger than a ball
            let big = bigToys.contains(item.id)
            fit(w * (big ? 0.38 : 0.24), h * (big ? 0.15 : 0.11))
            return CGRect(x: w * 0.03, y: front - fh, width: fw, height: fh)
        case .bed:
            return .zero
        }
    }

    static let bigToys: Set<String> = ["bag", "track"]

    /// things that stand on the floor get a soft shadow under them (not wall things or beds,
    /// whose pictures have their own)
    static func standsOnFloor(_ item: CozyItem) -> Bool {
        switch item.spot {
        case .floor, .toy: return true
        case .climb: return true
        case .wall, .bed: return false
        }
    }

    /// behind the cat, back to front (the floor thing and the toy go in front of the cat and the bed)
    static let behind: [CozySpot] = [.wall, .climb, .bed]

/// How a cat sits in a bed, in fractions of the bed picture: `cx`, `seat` = where the cat's paws rest;
    /// `hole` = the hollow the cat sits in (an ellipse). Everything of the bed below the hollow's middle and
    /// outside it is the front rim, drawn again over the cat so it sits down in the bed. `width` in cat size units.
    /// `solid`: the bed's front is a wall all the way across (a box, a cup, a basket), so all of it below the
    /// hollow covers the cat; otherwise only the part under the hollow does, fading at its sides.
    struct Bed { var cx: CGFloat = 0.5; var seat: CGFloat; var hole: CGRect?; var width: CGFloat; var solid = false }
    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
        CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
    }
    static let beds: [String: Bed] = [
        "donut": Bed(seat: 0.62, hole: ellipse(0.5, 0.37, 0.27, 0.19), width: 0.98),
        "basket": Bed(seat: 0.52, hole: ellipse(0.5, 0.30, 0.38, 0.15), width: 0.86, solid: true),
        "cloud": Bed(seat: 0.66, hole: ellipse(0.5, 0.50, 0.25, 0.15), width: 1.09),
        "box": Bed(cx: 0.47, seat: 0.55, hole: ellipse(0.47, 0.20, 0.30, 0.12), width: 0.86, solid: true),
                "teacup": Bed(cx: 0.43, seat: 0.50, hole: ellipse(0.43, 0.20, 0.33, 0.10), width: 0.90, solid: true),
        "sofa": Bed(seat: 0.66, hole: ellipse(0.5, 0.50, 0.28, 0.13), width: 0.94),
        "heatpad": Bed(seat: 0.45, hole: nil, width: 0.86),           // flat: the cat sits on top
    ]
    static func bed(_ item: CozyItem) -> Bed { beds[item.id] ?? Bed(seat: 0.6, hole: nil, width: 1.06) }
}

/// A soft shadow on the floor under a thing, so it stands on the floor instead of floating.
struct CozyContactShadow: View {
    let frame: CGRect
    var body: some View {
        Ellipse()
            .fill(Color(hex: 0x5A2018).opacity(0.22))
            .frame(width: frame.width * 0.82, height: max(4, frame.width * 0.10))
            .blur(radius: max(2, frame.width * 0.03))
            .position(x: frame.midX, y: frame.maxY - frame.width * 0.02)
            .allowsHitTesting(false)
    }
}

/// The front rim of the bed, over the cat, so the cat sits down in the bed instead of in front of it.
struct CozyBedFront: View {
    let item: CozyItem
    let size: CGSize
    var body: some View {
        let bed = CozyLayout.bed(item)
        if let hole = bed.hole {
            let f = CozyLayout.frame(item, in: size)
            Image(item.art).resizable().scaledToFit()
                .frame(width: f.width, height: f.height)
                .mask {
                    // only the bed's front, fully covering: below the lower edge of the hollow. A tail lying over the
                    // bed's side stays in front of it, and anything going down into the bed is hidden along the curve
                    // of the rim, not along a straight line.
                    Canvas { ctx, s in
                        // the front is at least as wide as the cat's hind paws (about 0.37 u to each side), so no paw
                        // sits on a see-through edge; past the hollow it follows the same curve down into the bed
                        let rx = max(hole.width / 2, 0.37 / bed.width)
                        let h = CGRect(x: (hole.midX - rx) * s.width, y: hole.minY * s.height, width: rx * 2 * s.width, height: hole.height * s.height)
                        var front = Path()
                        let steps = 24
                        // a solid front reaches the bed's sides; an open one stops at the hollow's sides
                        let left = bed.solid ? 0 : h.minX, right = bed.solid ? s.width : h.maxX
                        front.move(to: CGPoint(x: left, y: s.height))
                        if bed.solid { front.addLine(to: CGPoint(x: 0, y: h.midY)) }
                        for i in 0...steps {
                            let a = Double.pi - Double.pi * Double(i) / Double(steps)
                            front.addLine(to: CGPoint(x: h.midX + h.width / 2 * CGFloat(cos(a)), y: h.midY + h.height / 2 * CGFloat(sin(a))))
                        }
                        if bed.solid { front.addLine(to: CGPoint(x: s.width, y: h.midY)) }
                        front.addLine(to: CGPoint(x: right, y: s.height))
                        front.closeSubpath()
                        ctx.addFilter(.blur(radius: 1.5))
                        ctx.fill(front, with: .color(.black))
                    }
                }
                .position(x: f.midX, y: f.midY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The room picture, filling the space and cut to it.
struct CozyRoomPicture: View {
    let room: CozyRoom
    var body: some View {
        GeometryReader { g in
            Image(room.art)
                .resizable()
                .scaledToFill()
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// The floor thing, in front of the cat and the bed so it is always fully seen.
struct CozyFrontItems: View {
    let items: [CozySpot: CozyItem]
    let size: CGSize
    var body: some View {
        ZStack(alignment: .topLeading) {
            if let item = items[.floor] {
                let f = CozyLayout.frame(item, in: size)
                CozyContactShadow(frame: f)
                Image(item.art).resizable().scaledToFit()
                    .frame(width: f.width, height: f.height)
                    .position(x: f.midX, y: f.midY)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The items that stand behind the cat.
struct CozyBackItems: View {
    let items: [CozySpot: CozyItem]
    let size: CGSize
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(CozyLayout.behind, id: \.self) { spot in
                if let item = items[spot] {
                    let f = CozyLayout.frame(item, in: size)
                    if CozyLayout.standsOnFloor(item) { CozyContactShadow(frame: f) }
                    Image(item.art).resizable().scaledToFit()
                        .frame(width: f.width, height: f.height)
                        .position(x: f.midX, y: f.midY)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The toy in front of the cat: tap it and it hops, and the cat pounces.
struct CozyToy: View {
    let item: CozyItem
    let size: CGSize
    /// how far through its hop the toy is: 0 and 1 = resting, in between = in the air
    var hop: CGFloat = 0
    var onTap: (() -> Void)? = nil
    var body: some View {
        let f = CozyLayout.frame(item, in: size)
        let lift = sin(hop * .pi) * f.height * 0.9
        CozyContactShadow(frame: f).opacity(1 - 0.6 * Double(sin(hop * CGFloat.pi)))
        Image(item.art).resizable().scaledToFit()
            .frame(width: f.width, height: f.height)
            .rotationEffect(.degrees(Double(hop) * 360))
            .scaleEffect(x: 1 + 0.08 * sin(hop * .pi * 3), y: 1 - 0.08 * sin(hop * .pi * 3), anchor: .bottom)
            .position(x: f.midX, y: f.midY - lift)
            .onTapGesture { onTap?() }
            .allowsHitTesting(onTap != nil)
            .accessibilityElement()
            .accessibilityLabel("\(item.name). Tap to play")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onTap?() }
    }
}

/// Magic and a room don't go together on one cat (both on one screen is too much, Alina 2026-12-26). This says so
/// wherever the player picks one of them, or nothing when it doesn't matter for this cat.
struct MagicRoomNote: View {
    @ObservedObject var store: CollectionStore
    let cat: Breed
    /// true on a page where the player picks a room, false where they pick magic
    let pickingRoom: Bool
    private var text: String? {
        let hasRoom = store.room(for: cat.id) != nil
        if pickingRoom {
            guard store.chosenMagic(for: cat) != nil else { return nil }
            return hasRoom ? "\(cat.name)'s magic is off while \(cat.name) has a room. Pick No room to bring it back."
                           : "Picking a room turns off \(cat.name)'s magic, so the screen doesn't get too busy."
        }
        return hasRoom ? "Magic is off for \(cat.name) while \(cat.name) has a room. Pick No room in the Corner to use magic again." : nil
    }
    var body: some View {
        if let text {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundColor(Palette.red)
                Text(text).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(Palette.ink)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Palette.card))
            .accessibilityElement(children: .combine)
        }
    }
}

/// Corner tab of the store: rooms and the things in them, bought with treats.
struct CozyCornerView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var schedule = SaleSchedule.shared
    let cat: Breed
    /// opens the Treats tab (not enough treats)
    var onTreats: () -> Void

    /// "rooms" or a spot's raw value
    @State private var tab: String
    /// what is being looked at in each tab: a room id, an item id, or "none" (empty spot)
    @State private var picked: [String: String] = [:]
    /// when the toy in the preview was last tapped
    @State private var toyTapped: Date?
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    init(store: CollectionStore, cat: Breed, startTab: String = "rooms", onTreats: @escaping () -> Void) {
        self.store = store
        self.cat = cat
        self.onTreats = onTreats
        _tab = State(initialValue: startTab)
    }

    /// series rooms wait until their boxes are on sale (rooms already bought stay)
    private func available(_ r: CozyRoom) -> Bool {
        guard let sid = r.series else { return true }
        return store.owns(r) || schedule.shopSeries().contains { $0.id == sid }
    }
    private var rooms: [CozyRoom] { CozyRoom.all.filter(available) }

    /// the room in the preview: the one picked in the Rooms tab ("none" = no room), else this cat's room
    private var previewRoom: CozyRoom? {
        if let id = picked["rooms"] { return CozyRoom.by(id) }
        return store.room(for: cat.id)
    }
    /// the item on each spot in the preview: the one being looked at, else what stands there
    private var previewItems: [CozySpot: CozyItem] {
        var d: [CozySpot: CozyItem] = [:]
        for s in CozySpot.allCases {
            if let id = picked[s.rawValue] {
                if let i = CozyItem.by(id) { d[s] = i }
            } else if let i = store.cozyItem(on: s, for: cat.id) { d[s] = i }
        }
        return d
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                preview
                tabs
                    .onAppear { if !schedule.cozyOpen(tab), let first = schedule.cozyParts.first { tab = first } }
                if tab == "rooms" { MagicRoomNote(store: store, cat: cat, pickingRoom: true) }
                LazyVGrid(columns: columns, spacing: 10) {
                    if tab == "rooms" {
                        noRoomTile
                        ForEach(rooms) { r in roomTile(r) }
                    } else if let spot = CozySpot(rawValue: tab) {
                        noneTile(spot)
                        ForEach(CozyItem.on(spot)) { i in itemTile(i) }
                    }
                }
                Text(schedule.cozyOpen("rooms")
                     ? "Each cat has its own corner: pick a room and things for \(cat.name), then switch cats to set up the next one. Bought rooms and things are yours to keep and work for every cat. Tap the toy to play."
                     : "Each cat has its own corner: pick things for \(cat.name), then switch cats to set up the next one. Bought things are yours to keep and work for every cat. Tap the toy to play.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionButton.modifier(StoreBottomBar()) }
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
    }

    /// The preview is the pet screen itself, drawn at a phone's size and shrunk, cut to the part from just under
    /// the top buttons to just above the cat picker, so everything stands exactly where it will on the pet screen.
    private static let phone = CGSize(width: 390, height: 845)
    private static let cutTop: CGFloat = 0.12, cutBottom: CGFloat = 0.88
    private static let previewHeight: CGFloat = 380
    private var preview: some View {
        let scale = Self.previewHeight / ((Self.cutBottom - Self.cutTop) * Self.phone.height)
        let size = Self.phone
        let items = previewItems
        return ZStack(alignment: .topLeading) {
            if let room = previewRoom { CozyRoomPicture(room: room) } else { Palette.card }
            CozyBackItems(items: items, size: size)
            TimelineView(.animation) { t in
                let now = t.date.timeIntervalSinceReferenceDate
                let hop = toyTapped.map { CGFloat(min(1, max(0, t.date.timeIntervalSince($0) / 0.6))) } ?? 0
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, s in
                        CatArt(breed: cat, placement: .room, squish: sin(hop * .pi) * 0.6,
                               lean: CGPoint(x: -0.8 * sin(hop * .pi), y: 0),
                               tailPhase: now * 1.8, clock: now, noShadow: items[.bed] != nil).drawCat(ctx, s)
                    }
                    .allowsHitTesting(false)
                    if let bed = items[.bed] { CozyBedFront(item: bed, size: size) }
                    CozyFrontItems(items: items, size: size)
                    if let toy = items[.toy] {
                        CozyToy(item: toy, size: size, hop: hop) { bounce() }
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .scaleEffect(scale, anchor: .topLeading)
        .offset(y: -Self.cutTop * size.height * scale)
        .frame(width: size.width * scale, height: Self.previewHeight, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .contentShape(RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Palette.outlineButton.opacity(0.5), lineWidth: 1))
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            Text(schedule.cozyStarted("rooms") ? "\(cat.name) · \(previewRoom?.name ?? "No room")" : cat.name)
                .font(.system(size: 12, weight: .heavy))
                .foregroundColor(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Palette.ink.opacity(0.85)))
                .offset(y: 12)
        }
        .padding(.bottom, 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview: \(cat.name), \(previewRoom?.name ?? "no room")")
    }

    private func bounce() { toyTapped = Date() }

    /// only the parts of the Corner on sale
    private var cornerTabs: [(String, String)] {
        ([("rooms", "Rooms")] + CozySpot.allCases.map { ($0.rawValue, $0.title) }).filter { schedule.cozyOpen($0.0) }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(cornerTabs, id: \.0) { t in
                    Button(t.1) { tab = t.0 }
                        .font(.system(size: 14, weight: t.0 == tab ? .heavy : .bold))
                        .foregroundColor(t.0 == tab ? Palette.cream : Palette.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(t.0 == tab ? Palette.ink : Palette.card))
                        .overlay(Capsule().strokeBorder(Palette.outlineButton, lineWidth: t.0 == tab ? 0 : 1.2))
                        .accessibilityAddTraits(t.0 == tab ? .isSelected : [])
                }
            }
        }
    }

    // MARK: tiles

    private func tile<Art: View>(title: String, status: String, statusColor: Color, selected: Bool,
                                 @ViewBuilder art: () -> Art, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                art().frame(height: 58)
                Text(title)
                    .font(.system(size: 13, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .foregroundColor(Palette.ink)
                Text(status)
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(statusColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 116)
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20)
                .strokeBorder(selected ? Palette.red : Palette.outlineButton.opacity(0.6), lineWidth: selected ? 2.5 : 1.2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title + ", \(status)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var noRoomTile: some View {
        let inUse = store.room(for: cat.id) == nil
        return tile(title: "No room", status: inUse ? "In use" : "", statusColor: Palette.red, selected: previewRoom == nil) {
            Image(systemName: "nosign")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(Palette.muted)
        } action: { picked["rooms"] = "none" }
    }

    private func roomTile(_ r: CozyRoom) -> some View {
        let inUse = store.room(for: cat.id)?.id == r.id
        let status = inUse ? "In use" : store.owns(r) ? (r.price == 0 ? "Free" : "Owned") : "\(r.price) treats"
        return tile(title: r.name, status: status, statusColor: inUse ? Palette.red : Palette.muted,
                    selected: previewRoom?.id == r.id) {
            Image(r.art).resizable().scaledToFill()
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        } action: { picked["rooms"] = r.id }
    }

    private func itemTile(_ i: CozyItem) -> some View {
        let inRoom = store.cozyItem(on: i.spot, for: cat.id)?.id == i.id
        let status = inRoom ? "In use" : store.owns(i) ? (i.price == 0 ? "Free" : "Owned") : "\(i.price) treats"
        return tile(title: i.name, status: status, statusColor: inRoom ? Palette.red : Palette.muted,
                    selected: previewItems[i.spot]?.id == i.id) {
            Image(i.art).resizable().scaledToFit().frame(width: 72, height: 58)
        } action: {
            picked[i.spot.rawValue] = i.id
            if i.spot == .toy { bounce() }
        }
    }

    private func noneTile(_ spot: CozySpot) -> some View {
        let empty = store.cozyItem(on: spot, for: cat.id) == nil
        return tile(title: "Nothing", status: empty ? "In use" : "", statusColor: Palette.red,
                    selected: previewItems[spot] == nil) {
            Image(systemName: "nosign")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(Palette.muted)
        } action: { picked[spot.rawValue] = "none" }
    }

    // MARK: the button under the grid

    private var actionButton: some View {
        let (title, enabled, action) = actionFor()
        return Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .heavy))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Palette.red.opacity(enabled ? 1 : 0.45)))
        }
        .disabled(!enabled)
    }

    /// what the button says and does for what is being looked at in this tab. Every choice is for this cat only,
    /// and changes only what it says: a room doesn't bring things, a thing doesn't bring a room.
    private func actionFor() -> (String, Bool, () -> Void) {
        let id = cat.id
        if tab == "rooms" {
            guard let r = previewRoom else {
                if store.room(for: id) == nil { return ("\(cat.name) has no room", false, {}) }
                return ("No room for \(cat.name)", true, { store.useRoom("none", for: id) })
            }
            if !store.owns(r) {
                let short = max(0, r.price - store.treats)
                if short > 0 { return ("Get \(r.name) · \(short) more treats needed", true, onTreats) }
                return ("Get \(r.name) · \(r.price)", true, { if store.buyCozy(r.id, price: r.price) { store.useRoom(r.id, for: id) } })
            }
            if store.room(for: id)?.id == r.id { return ("\(cat.name) has \(r.name)", false, {}) }
            return ("Use \(r.name) for \(cat.name)", true, { store.useRoom(r.id, for: id) })
        }
        guard let spot = CozySpot(rawValue: tab) else { return ("", false, {}) }
        guard let item = previewItems[spot] else {
            if store.cozyItem(on: spot, for: id) == nil { return ("Nothing on the \(spot.title.lowercased()) spot", false, {}) }
            return ("Take it away from \(cat.name)", true, { store.place(nil, on: spot, for: id) })
        }
        if !store.owns(item) {
            let short = max(0, item.price - store.treats)
            if short > 0 { return ("Get \(item.name) · \(short) more treats needed", true, onTreats) }
            return ("Get \(item.name) · \(item.price)", true, {
                if store.buyCozy(item.id, price: item.price) { store.place(item, on: spot, for: id) }
            })
        }
        if store.cozyItem(on: spot, for: id)?.id == item.id { return ("\(cat.name) has \(item.name)", false, {}) }
        return ("Give \(item.name) to \(cat.name)", true, { store.place(item, on: spot, for: id) })
    }
}

// MARK: - The store: every shop behind one button

/// A new kind of thing to sell gets a tab here, not another button on the pet screen.
enum StoreTab: String, CaseIterable, Identifiable {
    case boxes, magic, corner, treats
    var id: String { rawValue }
    var title: String {
        switch self { case .boxes: return "Boxes"; case .magic: return "Magic"; case .corner: return "Corner"; case .treats: return "Treats" }
    }
}

/// The button at the bottom of a store tab: stays in place while the tab scrolls under it.
struct StoreBottomBar: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Palette.cream.ignoresSafeArea(edges: .bottom))
    }
}

struct StoreView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var schedule = SaleSchedule.shared
    let cat: Breed
    @Binding var tab: StoreTab
    /// what the Corner tab opens on: "rooms" or a spot's raw value
    var startCorner = "rooms"
    /// a box of this series is ready to open (just bought, or already waiting)
    var onOpenBox: (Series) -> Void
    var onClose: () -> Void
    /// the "New series" pop-up opens the Boxes tab on its series, with the pass details when `startWithPass` is true
    var startSeries: Series? = nil
    var startWithPass = false

    /// the pass details open by themselves only once, not each time the Boxes tab comes back
    @State private var switched = false

    var body: some View {
        VStack(spacing: 10) {
            header
            tabs
            Group {
                switch tab {
                case .boxes:
                    ShopView(store: store, onOpenBox: onOpenBox, startSeries: startSeries, startWithPass: startWithPass && !switched)
                case .magic:
                    MagicShopView(store: store, cat: cat, onTreats: { go(.treats) })
                case .corner:
                    CozyCornerView(store: store, cat: cat, startTab: startCorner, onTreats: { go(.treats) })
                case .treats:
                    TreatsView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, 12)
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
    }

    private func go(_ t: StoreTab) {
        switched = true
        tab = t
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
            Text("Store")
                .font(.system(size: 30, weight: .heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            TreatsChip(treats: store.treats) { go(.treats) }
        }
        .padding(.horizontal, 20)
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(StoreTab.allCases.filter { $0 != .corner || !schedule.cozyParts.isEmpty }) { t in
                let on = t == tab
                Button { go(t) } label: {
                    VStack(spacing: 3) {
                        icon(t).frame(height: 22)
                        Text(t.title).font(.system(size: 13, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundColor(on ? Palette.giftIcon : Palette.body)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(RoundedRectangle(cornerRadius: 16).fill(on ? Palette.card : Color.clear))
                    .overlay(alignment: .top) {
                        if dot(t) {
                            Circle().fill(Palette.red).frame(width: 9, height: 9).offset(x: 18, y: 6)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t.title + (dot(t) ? ", something new" : ""))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 20).fill(Palette.chip))
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func icon(_ t: StoreTab) -> some View {
        switch t {
        case .boxes: Image(systemName: "gift").font(.system(size: 18, weight: .semibold))
        case .magic: Image(systemName: "wand.and.stars").font(.system(size: 18, weight: .semibold))
        case .corner: Image(systemName: "house").font(.system(size: 17, weight: .semibold))
        case .treats: TreatIcon(width: 24)
        }
    }

    /// new cats or a box to open, a corner that was never set up, or today's treats
    private func dot(_ t: StoreTab) -> Bool {
        switch t {
        case .boxes:
            return store.totalUnopened > 0
                || schedule.shopSeries().contains { schedule.isOnSale($0) && !store.shopSeen($0) }
        case .magic: return false
        case .corner: return !schedule.cozyParts.isEmpty && !store.cozyData.anySetUp
        case .treats: return !store.dailyVisit().collected
        }
    }
}

// MARK: - Style: quick switching on the pet screen

/// Only things the player already owns: a tap puts them on. Each page ends with a way into the store for more.
struct StyleSheet: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var schedule = SaleSchedule.shared
    let cat: Breed
    /// opens the store on a tab (and in the Corner tab on "rooms" or a spot)
    var onStore: (StoreTab, String) -> Void
    @Environment(\.dismiss) private var dismiss

    /// "magic", "rooms" or a spot's raw value
    @State private var page = "magic"
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    private var isGlow: Bool { cat.glow?.petSparkles.isEmpty == false }
    /// what the cat wears now: a magic id, "glow" (Glow Fluff's own glow) or "none"
    private var worn: String {
        let standard = isGlow ? "glow" : "none"
        guard let id = store.wornMagicID(cat.id) else { return standard }
        if let m = Magic.by(id), !store.ownsMagic(m) { return standard }
        return id == "glow" && !isGlow ? standard : id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Style").font(.system(size: 24, weight: .heavy)).accessibilityAddTraits(.isHeader)
                    Text(page == "magic" ? "What flies out when you pet \(cat.name)" : "\(cat.name)'s own corner")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Palette.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer()
                Button { dismiss() } label: {
                    Text("Done")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(Palette.red))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            pages
            ScrollView {
                VStack(spacing: 12) {
                    if page == "magic" || page == "rooms" { MagicRoomNote(store: store, cat: cat, pickingRoom: page == "rooms") }
                    LazyVGrid(columns: columns, spacing: 10) { tiles }
                    if page == "magic" && worn != "glow" {
                        Button(worn == "none" ? "Take magic off all my cats" : "Use on all my cats") {
                            store.wear(worn, on: store.ownedCatIDs)
                        }
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(Palette.link)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    if page != "magic" && (store.room(for: cat.id) != nil || !store.cozyItems(for: cat.id).isEmpty) {
                        Button("Same corner for all my cats") { store.copyCorner(from: cat.id, to: store.ownedCatIDs) }
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundColor(Palette.link)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .padding(.top, 22)
        .background(Palette.cream.ignoresSafeArea())
        .foregroundColor(Palette.ink)
        // low enough to see the cat change behind it
        .presentationDetents([.height(380), .large])
        .presentationDragIndicator(.visible)
    }

    private var pages: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach([("magic", "Magic")] + ([("rooms", "Room")] + CozySpot.allCases.map { ($0.rawValue, $0.title) })
                            .filter { schedule.cozyStarted($0.0) }, id: \.0) { p in
                    Button(p.1) { page = p.0 }
                        .font(.system(size: 14, weight: p.0 == page ? .heavy : .bold))
                        .foregroundColor(p.0 == page ? Palette.cream : Palette.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(Capsule().fill(p.0 == page ? Palette.ink : Palette.card))
                        .overlay(Capsule().strokeBorder(Palette.outlineButton, lineWidth: p.0 == page ? 0 : 1.2))
                        .accessibilityAddTraits(p.0 == page ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var tiles: some View {
        if page == "magic" {
            magicTile("none", "None", nil)
            if isGlow, let look = cat.glow { magicTile("glow", "Own glow", .glow(look.petSparkles)) }
            ForEach(store.ownedMagic) { m in magicTile(m.id, m.name, m) }
            moreTile(.magic)
        } else if page == "rooms" {
            tile("No room", on: store.room(for: cat.id) == nil) { noneIcon } action: { store.useRoom("none", for: cat.id) }
            ForEach(CozyRoom.all.filter { store.owns($0) }) { r in
                tile(r.name, on: store.room(for: cat.id)?.id == r.id) {
                    Image(r.art).resizable().scaledToFill()
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                } action: { store.useRoom(r.id, for: cat.id) }
            }
            if schedule.cozyOpen(page) { moreTile(.corner) }
        } else if let spot = CozySpot(rawValue: page) {
            tile("Nothing", on: store.cozyItem(on: spot, for: cat.id) == nil) { noneIcon } action: { store.place(nil, on: spot, for: cat.id) }
            ForEach(CozyItem.on(spot).filter { store.owns($0) }) { i in
                tile(i.name, on: store.cozyItem(on: spot, for: cat.id)?.id == i.id) {
                    Image(i.art).resizable().scaledToFit().frame(width: 72, height: 58)
                } action: { store.place(i, on: spot, for: cat.id) }
            }
            if schedule.cozyOpen(page) { moreTile(.corner) }
        }
    }

    private var noneIcon: some View {
        Image(systemName: "nosign").font(.system(size: 28, weight: .semibold)).foregroundColor(Palette.muted)
    }

    private func magicTile(_ id: String, _ title: String, _ m: Magic?) -> some View {
        tile(title, on: worn == id) {
            if let m { MagicIcon(magic: m, side: 40) } else { noneIcon }
        } action: {
            store.wear(id, on: [cat.id])
            if let m { Purr.shared.playMagic(m.sound) }
        }
    }

    private func moreTile(_ t: StoreTab) -> some View {
        tile("More in store", on: false) {
            Image(systemName: "plus").font(.system(size: 24, weight: .heavy)).foregroundColor(Palette.red)
        } action: { onStore(t, page == "magic" ? "rooms" : page) }
    }

    private func tile<Art: View>(_ title: String, on: Bool, @ViewBuilder art: () -> Art, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                art().frame(height: 58)
                Text(title)
                    .font(.system(size: 13, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 100)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 20).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20)
                .strokeBorder(on ? Palette.red : Palette.outlineButton.opacity(0.6), lineWidth: on ? 2.5 : 1.2))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
