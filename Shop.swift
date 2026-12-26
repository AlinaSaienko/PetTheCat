import SwiftUI
import StoreKit

// MARK: - Paid boxes (StoreKit 2)
//
// Every paid series (Catalog.paid) has two products in App Store Connect:
//   • a consumable box:  com.alinasaienko.PetTheCat.glowbox, …cubsbox            (€0.99 / $0.99)
//   • a weekly pass:     com.alinasaienko.PetTheCat.glowpass.weekly, …cubspass.weekly
//                        auto-renewable, 1 week (€3.99 / $3.99), each in its own subscription group
// A pass gives 7 boxes of its series per paid week: one when the week starts and one every 24 h after,
// for as long as that week is paid for. Boxes nobody opened wait (they never expire).
//
// Which series are on sale comes from the backend (SaleSchedule below), so a series can ship in a
// build before its sale starts. Boxes already bought can always be opened.
//
// The phone is the source of truth: StoreKit checks Apple's signature on every transaction, and
// boxes go into CollectionStore (saved locally and in iCloud). Every purchase is also sent to our
// Supabase backend (Backend.swift), which double-checks it with Apple and keeps a record.

@MainActor
final class Shop: ObservableObject {
    static let shared = Shop()

    static let boxesPerPass = 7
    static let day: TimeInterval = 24 * 60 * 60

    @Published private(set) var productsByID: [String: Product] = [:]
    /// the running pass of each series, by series id
    @Published private(set) var passStates: [String: PassState] = [:]
    @Published private(set) var busy = false
    /// a short note for the person (purchase pending approval, failed …)
    @Published var notice: String?
    /// whether the App Store has answered yet
    @Published private(set) var products: ProductsState = .loading

    enum ProductsState { case loading, ready, unavailable }

    struct PassState: Equatable {
        let transactionID: String
        let started: Date
        let expires: Date
        /// boxes of this week handed out so far (1…7)
        let given: Int
        let willRenew: Bool
        /// when the next daily box drops, nil when this week has none left
        let nextBox: Date?
    }

    private let store = CollectionStore.shared
    private var updates: Task<Void, Never>?
    private var loaded = false

    private init() {
        // purchases made outside the app (renewals, Ask to Buy approvals, other devices, refunds)
        updates = Task.detached { [weak self] in
            for await result in StoreKit.Transaction.updates {
                await self?.handle(result)
            }
        }
    }

    private static var boxIDs: [String] { Catalog.paid.compactMap(\.paid).flatMap { [$0.boxID, $0.passID] } }
    /// boxes and passes, plus the Pet Magic treat packs (consumables, see Treats.packs)
    private static var allIDs: [String] { boxIDs + Treats.packs.map(\.id) }

    func box(_ s: Series) -> Product? { s.paid.flatMap { productsByID[$0.boxID] } }
    func pass(_ s: Series) -> Product? { s.paid.flatMap { productsByID[$0.passID] } }
    func passState(_ s: Series) -> PassState? { passStates[s.id] }

    /// whether this series' box and pass can be bought
    func availability(_ s: Series) -> ProductsState {
        if box(s) != nil && pass(s) != nil { return .ready }
        return products == .loading ? .loading : .unavailable
    }

    /// Local prices from the App Store ("€0.99"); a fallback until the products load.
    func boxPrice(_ s: Series) -> String { box(s)?.displayPrice ?? "$0.99" }
    func passPrice(_ s: Series) -> String { pass(s)?.displayPrice ?? "$3.99" }
    func pricePerPassBox(_ s: Series) -> String {
        guard let pass = pass(s) else { return "$0.57" }
        return (pass.price / Decimal(Self.boxesPerPass)).formatted(pass.priceFormatStyle)
    }

    // MARK: Loading

    /// Loads products and hands out any boxes that are due. Safe to call often.
    func refresh() async {
        if !loaded {
            if products != .ready { products = .loading }
            if let list = try? await Product.products(for: Self.allIDs) {
                var map = productsByID
                for p in list { map[p.id] = p }
                productsByID = map
                loaded = Self.boxIDs.allSatisfy { map[$0] != nil } && Self.allIDs.allSatisfy { map[$0] != nil }
            }
            products = productsByID.isEmpty ? .unavailable : .ready
            for await result in StoreKit.Transaction.unfinished { await handle(result) }
        }
        await refreshPass()
        Backend.shared.retryPending()
    }

    // MARK: Buying

    /// a treat pack's product, once the App Store has returned it
    func treatPack(_ id: String) -> Product? { productsByID[id] }

    /// Buys a treat pack. The treats are added in handle(_:) once StoreKit confirms the purchase.
    func buyTreats(_ id: String) async -> Bool {
        guard let product = productsByID[id] else {
            #if DEBUG
            notice = "Treat packs aren't on sale yet: the App Store didn't return them. Either they aren't set up in App Store Connect yet, the phone is offline, or (in Xcode) the scheme isn't using PocketPurr.storekit."
            #else
            notice = "Treat packs aren't available right now. Please try again later."
            #endif
            loaded = false
            Task { await refresh() }
            return false
        }
        busy = true
        defer { busy = false }
        var options: Set<Product.PurchaseOption> = []
        if let token = UUID(uuidString: store.playerID) { options.insert(.appAccountToken(token)) }
        do {
            switch try await product.purchase(options: options) {
            case .success(let result): return await handle(result)
            case .pending: notice = "Waiting for approval. Your treats arrive as soon as the purchase goes through."
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            notice = "The purchase didn't go through. You weren't charged."
        }
        return false
    }

    func buyBox(_ s: Series) async -> Bool { await buy(box(s), s) }
    func buyPass(_ s: Series) async -> Bool { await buy(pass(s), s) }

    private func buy(_ product: Product?, _ s: Series) async -> Bool {
        guard let product else {
            let name = s.paid?.boxName ?? "Boxes"
            #if DEBUG
            notice = "\(name)es aren't on sale yet. The App Store didn't return this box and pass: either they aren't set up in App Store Connect yet, the phone is offline, or (in Xcode) the scheme isn't using PocketPurr.storekit."
            #else
            notice = "\(name)es aren't available right now. Please try again later."
            #endif
            loaded = false
            Task { await refresh() }
            return false
        }
        busy = true
        defer { busy = false }
        var options: Set<Product.PurchaseOption> = []
        if let token = UUID(uuidString: store.playerID) { options.insert(.appAccountToken(token)) }
        do {
            switch try await product.purchase(options: options) {
            case .success(let result):
                return await handle(result)
            case .pending:
                notice = "Waiting for approval. Your box arrives as soon as the purchase goes through."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            notice = "The purchase didn't go through. You weren't charged."
        }
        return false
    }

    /// Restore: asks the App Store for this Apple ID's purchases again (brings back passes;
    /// single boxes are kept in iCloud with your cats).
    func restore() async {
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refreshPass()
            let names = Catalog.paid.filter { passStates[$0.id] != nil }.compactMap { $0.paid?.passName }
            notice = names.isEmpty ? "Purchases are up to date." : names.joined(separator: " and ") + " restored."
        } catch {
            notice = "Couldn't reach the App Store. Try again in a moment."
        }
    }

    // MARK: Transactions

    /// Adds what a transaction pays for, exactly once. Returns true if it was a new box or pass.
    @discardableResult
    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard case .verified(let t) = result else {
            // signature didn't check out: never give anything for it
            return false
        }
        var added = false
        if let s = Catalog.paid.first(where: { $0.paid?.boxID == t.productID }) {
            if t.revocationDate == nil {
                added = store.addBoughtBox(transactionID: String(t.id), series: s)
            }
        } else if let pack = Treats.packs.first(where: { $0.id == t.productID }) {
            if t.revocationDate == nil {
                added = store.addTreatPack(transactionID: String(t.id), amount: pack.amount)
            }
        } else if Catalog.paid.contains(where: { $0.paid?.passID == t.productID }) {
            await refreshPass()
            added = t.revocationDate == nil
        }
        Backend.shared.record(jws: result.jwsRepresentation, playerID: store.playerID)
        await t.finish()
        return added
    }

    /// Hands out every pass's daily boxes that are due, and works out what the shop shows.
    func refreshPass(now: Date = Date()) async {
        var current: [String: PassState] = [:]
        for await result in StoreKit.Transaction.all {
            guard case .verified(let t) = result,
                  let s = Catalog.paid.first(where: { $0.paid?.passID == t.productID }),
                  t.revocationDate == nil, let expires = t.expirationDate else { continue }
            let id = String(t.id)
            let start = t.purchaseDate
            // box i drops at start + i days, if that moment is still inside the paid week
            var due = 0
            for i in 0..<Self.boxesPerPass {
                let at = start.addingTimeInterval(Double(i) * Self.day)
                if at <= now && at < expires { due = i + 1 }
            }
            store.setPassBoxes(transactionID: id, count: due, series: s)
            if start <= now && now < expires, current[s.id] == nil || start > current[s.id]!.started {
                let next = start.addingTimeInterval(Double(due) * Self.day)
                current[s.id] = PassState(transactionID: id, started: start, expires: expires, given: due, willRenew: false,
                                          nextBox: due < Self.boxesPerPass && next < expires ? next : nil)
            }
        }
        for (sid, c) in current {
            guard let s = Catalog.series(id: sid) else { continue }
            var renews = false
            if let statuses = try? await pass(s)?.subscription?.status {
                for st in statuses {
                    if case .verified(let info) = st.renewalInfo, info.willAutoRenew { renews = true }
                }
            }
            current[sid] = PassState(transactionID: c.transactionID, started: c.started, expires: c.expires,
                                     given: c.given, willRenew: renews, nextBox: c.nextBox)
        }
        if passStates != current { passStates = current }
    }
}

// MARK: - When each paid series is on sale (set in the backend)
//
// Supabase table public.series_sales (readable with the app's publishable key):
//   series_id text  ("glow", "cubs" …)   starts_at timestamptz   ends_at timestamptz (empty = no end)
// A series is on sale from starts_at until ends_at. No row, or no starts_at, means not on sale
// (except before the app has ever reached the backend: then PaidInfo.onSaleByDefault decides).
// The last answer is cached, so the shop still knows offline.
// In Debug builds (run from Xcode) every series shows in the shop, so new ones can be tested early.

struct SaleWindow: Codable, Equatable {
    let seriesID: String
    let startsAt: Date?
    let endsAt: Date?

    func isOpen(at now: Date) -> Bool {
        guard let startsAt, startsAt <= now else { return false }
        return endsAt.map { now < $0 } ?? true
    }

    /// Reads the rows PostgREST returns (ISO 8601 dates, with or without fractions of a second).
    static func decodeRows(_ data: Data) -> [SaleWindow]? {
        struct Row: Decodable { let series_id: String; let starts_at: String?; let ends_at: String? }
        guard let rows = try? JSONDecoder().decode([Row].self, from: data) else { return nil }
        return rows.map { SaleWindow(seriesID: $0.series_id, startsAt: $0.starts_at.flatMap(parseDate), endsAt: $0.ends_at.flatMap(parseDate)) }
    }

    static func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

@MainActor
final class SaleSchedule: ObservableObject {
    static let shared = SaleSchedule()

    /// nil until the backend has answered once (on this device)
    @Published private(set) var windows: [String: SaleWindow]?

    private let cacheKey = "saleSchedule.v1"

    #if DEBUG
    static let showsEverySeries = true
    #else
    static let showsEverySeries = false
    #endif

    private init() {
        if let d = UserDefaults.standard.data(forKey: cacheKey), let list = try? JSONDecoder().decode([SaleWindow].self, from: d) {
            windows = Dictionary(list.map { ($0.seriesID, $0) }, uniquingKeysWith: { a, _ in a })
        }
    }

    /// Is this paid series on sale right now?
    func isOnSale(_ s: Series, now: Date = Date()) -> Bool {
        Self.isOnSale(s, windows: windows, now: now)
    }

    nonisolated static func isOnSale(_ s: Series, windows: [String: SaleWindow]?, now: Date) -> Bool {
        guard let paid = s.paid else { return false }
        guard let windows else { return paid.onSaleByDefault }
        return windows[s.id]?.isOpen(at: now) ?? false
    }

    /// Has its sale started at some point (then it shows in My cats even after the sale ends)?
    func hasStarted(_ s: Series, now: Date = Date()) -> Bool {
        guard let paid = s.paid else { return true }
        guard let windows else { return paid.onSaleByDefault }
        return windows[s.id]?.startsAt.map { $0 <= now } ?? false
    }

    /// Cozy Corner parts on sale: "rooms" or a spot ("bed", "climb", "toy", "wall", "floor"), each a row
    /// "cozy_<part>" in series_sales. Nothing is on sale until the backend says so. Debug builds follow the backend
    /// too (unlike box series), so a build from Xcode shows exactly what players see.
    func cozyOpen(_ part: String, now: Date = Date()) -> Bool {
        windows?["cozy_" + part]?.isOpen(at: now) ?? false
    }
    func cozyOpen(_ spot: CozySpot) -> Bool { cozyOpen(spot.rawValue) }
    /// Has this part's sale started at some point? Then what players have of it keeps showing on their cats, even
    /// after its sale ends.
    func cozyStarted(_ part: String, now: Date = Date()) -> Bool {
        windows?["cozy_" + part]?.startsAt.map { $0 <= now } ?? false
    }
    func cozyStarted(_ spot: CozySpot) -> Bool { cozyStarted(spot.rawValue) }
    /// the Corner's parts on sale, in the order the store shows them
    var cozyParts: [String] { (["rooms"] + CozySpot.allCases.map(\.rawValue)).filter { cozyOpen($0) } }

    /// paid series the shop shows, in release order
    func shopSeries(now: Date = Date()) -> [Series] {
        Catalog.paid.filter { Self.showsEverySeries || isOnSale($0, now: now) }
    }

    func refresh() async {
        var c = URLComponents(url: Backend.url.appendingPathComponent("rest/v1/series_sales"), resolvingAgainstBaseURL: false)!
        c.queryItems = [URLQueryItem(name: "select", value: "series_id,starts_at,ends_at")]
        var req = URLRequest(url: c.url!)
        req.setValue(Backend.publishableKey, forHTTPHeaderField: "apikey")
        req.timeoutInterval = 15
        guard let answer = try? await URLSession.shared.data(for: req),
              (answer.1 as? HTTPURLResponse)?.statusCode == 200,
              let list = SaleWindow.decodeRows(answer.0) else { return }   // keep the cached schedule
        let map = Dictionary(list.map { ($0.seriesID, $0) }, uniquingKeysWith: { a, _ in a })
        if map != windows { windows = map }
        UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: cacheKey)
    }
}
