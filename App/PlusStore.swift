import StoreKit
import UIKit

/// Plus through Apple's own purchase system. One payment covers both people:
/// the buyer's phone writes the end date into the shared space and the partner's phone reads it.
@MainActor @Observable
final class PlusStore {
    typealias Plan = PlusPlan

    enum Outcome { case bought, waiting, cancelled, failed }

    private(set) var products: [Plan: Product] = [:]
    private(set) var couldNotLoad = false
    private(set) var isBuying = false
    @ObservationIgnored var onChange: (Date?) -> Void = { _ in }
    @ObservationIgnored private var planPageAsked: Date?
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var statusUpdates: Task<Void, Never>?

    func start() {
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                await transaction.finish()
                await self?.check(justArrived: await Self.isUnpaid(transaction) ? nil : transaction)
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
            for isSecondTry in [false, true] {
                switch try await product.purchase() {
                case .success(.verified(let transaction)):
                    await transaction.finish()
                    // To someone whose plan ended, iOS 27 can hand back the old one instead of selling a new one. Nothing was paid, so ask once more.
                    if !isSecondTry, let end = transaction.expirationDate, end <= .now { continue }
                    let until = await check(justArrived: await Self.isUnpaid(transaction) ? nil : transaction)
                    return until == nil ? .failed : .bought
                case .success(.unverified): return .failed
                case .pending: return .waiting
                case .userCancelled: return .cancelled
                @unknown default: return .failed
                }
            }
            return .failed
        } catch {
            return .failed
        }
    }

    /// Returns true if this Apple account has Plus.
    func restore() async -> Bool {
        try? await AppStore.sync()
        return await check() != nil
    }

    /// Apple's page to change or cancel the plan, over this app. When iOS says it can't show it, the same page opens in the browser,
    /// so nobody is kept from cancelling. On iOS 27 Apple's page sometimes doesn't come, without an error: then a second press opens the browser.
    func manage() {
        if let planPageAsked {
            if Date.now.timeIntervalSince(planPageAsked) > 3 { UIApplication.shared.open(AppInfo.applePlans) }
            return
        }
        planPageAsked = .now
        Task {
            defer { planPageAsked = nil }
            do {
                #if DEBUG
                // For the tests: Apple's page never comes, or iOS says that it can't.
                switch UserDefaults.standard.string(forKey: "planPage") {
                case "stays": try await Task.sleep(for: .seconds(600))
                case "fails": throw CancellationError()
                default: break
                }
                #endif
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { throw CancellationError() }
                try await AppStore.showManageSubscriptions(in: scene)
            } catch StoreKitError.userCancelled {
            } catch {
                await UIApplication.shared.open(AppInfo.applePlans)
            }
            await check()
        }
    }

    /// On iOS 27 Apple's list also holds plans nobody is paying for, with an end date still to come. Only their status gives them away:
    /// 0, which has no name, for one a parent refused, and billing retry for one whose card failed after any days of grace.
    /// No status at all, such as without internet, never locks out someone who paid.
    private static func isUnpaid(_ transaction: Transaction) async -> Bool {
        guard let state = await transaction.subscriptionStatus?.state else { return false }
        return state.rawValue == 0 || state == .inBillingRetryPeriod
    }

    /// Apple's list can lag a moment behind a renewal that was just announced, so that one is counted as well.
    @discardableResult
    func check(justArrived: Transaction? = nil) async -> Date? {
        var until: Date?
        if let justArrived, Plan(rawValue: justArrived.productID) != nil, justArrived.revocationDate == nil,
           let end = justArrived.expirationDate, end > .now { until = end }
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement, Plan(rawValue: transaction.productID) != nil,
                  transaction.revocationDate == nil, let end = transaction.expirationDate,
                  await !Self.isUnpaid(transaction) else { continue }
            // Apple still lists the plan during its days of grace after a failed payment, so keep Plus on for a day at a time.
            until = max(until ?? .distantPast, end > .now ? end : .now.addingTimeInterval(24 * 3600))
        }
        onChange(until)
        return until
    }
}
