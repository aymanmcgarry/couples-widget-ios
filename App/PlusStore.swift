import StoreKit

/// Plus through Apple's own purchase system. One payment covers both people:
/// the buyer's phone writes the end date into the shared space and the partner's phone reads it.
@MainActor @Observable
final class PlusStore {
    enum Plan: String, CaseIterable {
        case yearly = "sill.plus.yearly"
        case monthly = "sill.plus.monthly"
    }

    enum Outcome { case bought, waiting, cancelled, failed }

    private(set) var products: [Plan: Product] = [:]
    private(set) var couldNotLoad = false
    private(set) var isBuying = false
    @ObservationIgnored var onChange: (Date?) -> Void = { _ in }
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var statusUpdates: Task<Void, Never>?

    func start() {
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                await transaction.finish()
                await self?.check(justArrived: await Self.wasRefused(transaction) ? nil : transaction)
            }
        }
        // A purchase approved or finished later can show up here before it does above.
        statusUpdates = Task { [weak self] in
            for await status in Product.SubscriptionInfo.Status.updates {
                guard case .verified(let transaction) = status.transaction else { continue }
                await self?.check(justArrived: status.state == .subscribed ? transaction : nil)
            }
        }
        Task {
            await check()
            await load()
        }
    }

    func load() async {
        do {
            let found = try await Product.products(for: Plan.allCases.map(\.rawValue))
            products = Dictionary(uniqueKeysWithValues: found.compactMap { product in Plan(rawValue: product.id).map { ($0, product) } })
            couldNotLoad = products.count < Plan.allCases.count
        } catch {
            couldNotLoad = true
        }
    }

    func buy(_ plan: Plan) async -> Outcome {
        guard let product = products[plan], !isBuying else { return .failed }
        isBuying = true
        defer { isBuying = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await check()
                return .bought
            case .success(.unverified): return .failed
            case .pending: return .waiting
            case .userCancelled: return .cancelled
            @unknown default: return .failed
            }
        } catch {
            return .failed
        }
    }

    /// Returns true if this Apple account has Plus.
    func restore() async -> Bool {
        try? await AppStore.sync()
        return await check() != nil
    }

    /// On iOS 27 a purchase that a parent refused stays in Apple's list as if it were paid. Only its status, 0, gives it away:
    /// Apple's real ones are 1 to 5. No status at all, such as without internet, never locks out someone who paid.
    private static func wasRefused(_ transaction: Transaction) async -> Bool {
        await transaction.subscriptionStatus?.state.rawValue == 0
    }

    /// Apple's list can lag a moment behind a renewal that was just announced, so that one is counted as well.
    @discardableResult
    private func check(justArrived: Transaction? = nil) async -> Date? {
        var until: Date?
        if let justArrived, Plan(rawValue: justArrived.productID) != nil, justArrived.revocationDate == nil,
           let end = justArrived.expirationDate, end > .now { until = end }
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement, Plan(rawValue: transaction.productID) != nil,
                  transaction.revocationDate == nil, let end = transaction.expirationDate,
                  await !Self.wasRefused(transaction) else { continue }
            // Apple still lists the plan while it retries a failed payment, so keep Plus on for a day at a time.
            until = max(until ?? .distantPast, end > .now ? end : .now.addingTimeInterval(24 * 3600))
        }
        onChange(until)
        return until
    }
}
