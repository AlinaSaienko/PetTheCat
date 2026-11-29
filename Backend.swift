import Foundation

// MARK: - Supabase backend (purchase records)
//
// Every StoreKit transaction is sent to the `purchase` edge function, which asks Apple's
// App Store Server API about it and stores the result (supabase/ in this repo).
// Nothing in the app waits for this: boxes are given on the phone right away. If the phone is
// offline the report is kept and sent on a later launch.

final class Backend {
    static let shared = Backend()

    /// Project URL and publishable key (safe to ship in the app: tables are closed to it by RLS,
    /// it can only call the edge functions).
    static let url = URL(string: "https://tnqjopusrrdfxymcviaf.supabase.co")!
    static let publishableKey = "sb_publishable_ArTTVgABfFZY-T8XNQ_msA_fIiT59bz"

    private let pendingKey = "backend.pendingPurchases"
    private let queue = DispatchQueue(label: "backend")

    private struct Report: Codable, Equatable {
        let jws: String
        let playerID: String
    }

    func record(jws: String, playerID: String) {
        queue.async {
            var list = self.pending
            let r = Report(jws: jws, playerID: playerID)
            if !list.contains(r) { list.append(r) }
            self.pending = Array(list.suffix(50))
            self.send(r)
        }
    }

    func retryPending() {
        queue.async { self.pending.forEach(self.send) }
    }

    private var pending: [Report] {
        get {
            guard let d = UserDefaults.standard.data(forKey: pendingKey) else { return [] }
            return (try? JSONDecoder().decode([Report].self, from: d)) ?? []
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: pendingKey) }
    }

    private func send(_ r: Report) {
        guard !Self.publishableKey.hasPrefix("SUPABASE_") else { return }   // not configured yet
        var req = URLRequest(url: Self.url.appendingPathComponent("functions/v1/purchase"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(Self.publishableKey, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONEncoder().encode(["signedTransaction": r.jws, "playerId": r.playerID])
        req.timeoutInterval = 20
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            // 2xx: stored. 4xx: Apple doesn't know this transaction, retrying won't help.
            guard let code = (resp as? HTTPURLResponse)?.statusCode, code < 500 else { return }
            self.queue.async { self.pending.removeAll { $0 == r } }
        }.resume()
    }
}
