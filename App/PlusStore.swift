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

    func start() {
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.check()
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

    @discardableResult
    private func check() async -> Date? {
        var until: Date?
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement, Plan(rawValue: transaction.productID) != nil,
                  transaction.revocationDate == nil, let end = transaction.expirationDate else { continue }
            // Apple still lists the plan while it retries a failed payment, so keep Plus on for a day at a time.
            until = max(until ?? .distantPast, end > .now ? end : .now.addingTimeInterval(24 * 3600))
        }
        onChange(until)
        return until
    }
}
