import SwiftUI
import StoreKit
import Combine

// MARK: - Box shop (paid series: single boxes and a weekly pass each)

struct ShopView: View {
    @ObservedObject var store: CollectionStore
    @ObservedObject var shop = Shop.shared
    @ObservedObject var schedule = SaleSchedule.shared
    /// a box of this series is ready to open (just bought, or already waiting)
    var onOpenBox: (Series) -> Void
    var onClose: () -> Void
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
                header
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
        .alert("Box shop", isPresented: Binding(get: { shop.notice != nil }, set: { if !$0 { shop.notice = nil } })) {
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

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.tile).shadow(color: Palette.ink.opacity(0.08), radius: 5, y: 3))
            }
            .accessibilityLabel("Back")
            Text("Box shop")
                .font(.system(size: 30, weight: .heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let series {
                let waiting = store.unopened(series)
                Button {
                    if waiting > 0 { onOpenBox(series) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "gift.fill").foregroundColor(Palette.giftIcon)
                        Text("\(waiting)").font(.system(size: 14, weight: .heavy))
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Capsule().fill(Palette.chip))
                }
                .foregroundColor(Palette.ink)
                .accessibilityLabel("\(series.paid?.boxName ?? "Box")es waiting: \(waiting)")
            }
        }
        .padding(.horizontal, 4)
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
                        Text("Box shop").font(.system(size: 14, weight: .bold)).foregroundColor(Palette.link)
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
        .alert("Box shop", isPresented: Binding(get: { shop.notice != nil }, set: { if !$0 { shop.notice = nil } })) {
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
