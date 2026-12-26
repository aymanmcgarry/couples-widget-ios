import StoreKit
import StoreKitTest
import XCTest
@testable import Sill

/// Everything that can happen to a payment, played out by Apple's own test store.
@MainActor
final class PlusStoreTests: XCTestCase {
    private var shop: SKTestSession!
    private var plus: PlusStore!
    private var until: Date?

    override func setUp() async throws {
        shop = try SKTestSession(configurationFileNamed: "Plus")
        shop.resetToDefaultState()
        shop.clearTransactions()
        shop.disableDialogs = true
        // Apple's test store takes a moment to forget the previous test's purchase.
        for _ in 0..<100 {
            var left = 0
            for await _ in Transaction.currentEntitlements { left += 1 }
            if left == 0 { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        until = nil
        plus = PlusStore()
        plus.onChange = { [weak self] in self?.until = $0 }
        plus.start()
        try await wait("prices") { self.plus.products.count == 2 }
    }

    /// The screen tests run on the same simulator, and must not start with Plus already bought.
    override func tearDown() async throws {
        shop.clearTransactions()
    }

    private func wait(_ what: String, _ isDone: @MainActor () -> Bool) async throws {
        for _ in 0..<100 where !isDone() { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertTrue(isDone(), "Waited 10 seconds for \(what)")
    }

    private var hasPlus: Bool { until.map { $0 > .now } ?? false }

    func testPricesComeFromApple() {
        XCTAssertEqual(plus.products[.yearly]?.displayPrice, "$14.99")
        XCTAssertEqual(plus.products[.monthly]?.displayPrice, "$1.99")
        XCTAssertNil(plus.products[.yearly]?.subscription?.introductoryOffer, "the plan promises no trial")
    }

    func testBuyingEitherPlan() async throws {
        for plan in PlusStore.Plan.allCases {
            shop.clearTransactions()
            let outcome = await plus.buy(plan)
            XCTAssertEqual(outcome, .bought)
            XCTAssertTrue(hasPlus)
        }
    }

    func testCancelling() async throws {
        try await shop.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        let outcome = await plus.buy(.yearly)
        XCTAssertEqual(outcome, .cancelled)
        XCTAssertFalse(hasPlus)
    }

    func testFailedPayment() async throws {
        try await shop.setSimulatedError(.purchase(.productUnavailable), forAPI: .purchase)
        let outcome = await plus.buy(.yearly)
        XCTAssertEqual(outcome, .failed)
        XCTAssertFalse(hasPlus)
    }

    func testAskToBuyApproved() async throws {
        shop.askToBuyEnabled = true
        let outcome = await plus.buy(.yearly)
        XCTAssertEqual(outcome, .waiting)
        XCTAssertFalse(hasPlus)
        try await wait("the request") { !self.shop.allTransactions().isEmpty }
        try shop.approveAskToBuyTransaction(identifier: shop.allTransactions()[0].identifier)
        try await wait("Plus after approval") { self.hasPlus }
    }

    func testAskToBuyDeclined() async throws {
        shop.askToBuyEnabled = true
        _ = await plus.buy(.yearly)
        try await wait("the request") { !self.shop.allTransactions().isEmpty }
        try shop.declineAskToBuyTransaction(identifier: shop.allTransactions()[0].identifier)
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(hasPlus)
        // iOS 27 keeps the refused purchase in its list, so opening the app again must not unlock Plus either.
        let found = await plus.restore()
        XCTAssertFalse(found)
        XCTAssertFalse(hasPlus)
    }

    func testInterruptedPurchaseFinishesOnce() async throws {
        shop.interruptedPurchasesEnabled = true
        let outcome = await plus.buy(.yearly)
        XCTAssertNotEqual(outcome, .bought)
        XCTAssertFalse(hasPlus)
        shop.interruptedPurchasesEnabled = false
        guard let stuck = shop.allTransactions().first else { return XCTFail("No purchase to finish") }
        try shop.resolveIssueForTransaction(identifier: stuck.identifier)
        try await wait("Plus after the problem was solved") { self.hasPlus }
        XCTAssertEqual(shop.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testRefundLocksAgain() async throws {
        _ = await plus.buy(.yearly)
        XCTAssertTrue(hasPlus)
        try shop.refundTransaction(identifier: shop.allTransactions()[0].identifier)
        try await wait("Plus to end") { !self.hasPlus }
    }

    func testExpiryLocksAgain() async throws {
        _ = await plus.buy(.monthly)
        try shop.expireSubscription(productIdentifier: PlusStore.Plan.monthly.rawValue)
        try await Task.sleep(for: .seconds(1))
        let found = await plus.restore()
        XCTAssertFalse(found)
        XCTAssertFalse(hasPlus)
    }

    /// The plan ends by itself here. On iOS 27 one ended by the test store's own command behaves differently.
    func testSubscribingAgainAfterEitherPlanEnded() async throws {
        shop.timeRate = .oneRenewalEveryThirtySeconds
        for plan in PlusStore.Plan.allCases {
            shop.clearTransactions()
            var outcome = await plus.buy(plan)
            XCTAssertEqual(outcome, .bought)
            let first = try XCTUnwrap(shop.allTransactions().last)
            try shop.disableAutoRenewForTransaction(identifier: first.identifier)
            var stillOn = true
            for _ in 0..<60 where stillOn {
                try await Task.sleep(for: .seconds(1))
                stillOn = await plus.restore()
            }
            XCTAssertFalse(stillOn, "\(plan) didn’t end")
            outcome = await plus.buy(plan)
            XCTAssertEqual(outcome, .bought)
            XCTAssertTrue(hasPlus, "\(plan) was bought again and stayed off")
            XCTAssertTrue(shop.allTransactions().contains { $0.identifier != first.identifier }, "nothing new was sold")
        }
    }

    func testRenewalMovesTheEndDate() async throws {
        _ = await plus.buy(.monthly)
        let first = try XCTUnwrap(until)
        try shop.forceRenewalOfSubscription(productIdentifier: PlusStore.Plan.monthly.rawValue)
        try await wait("a later end date") { (self.until ?? .distantPast) > first }
    }

    func testFailedCardKeepsPlusDuringApplesGracePeriod() async throws {
        shop.billingGracePeriodIsEnabled = true
        shop.shouldEnterBillingRetryOnRenewal = true
        _ = await plus.buy(.monthly)
        try shop.forceRenewalOfSubscription(productIdentifier: PlusStore.Plan.monthly.rawValue)
        try await Task.sleep(for: .seconds(1))
        let found = await plus.restore()
        XCTAssertTrue(found, "Apple is still trying the card")
    }

    func testFailedCardEndsPlusWithoutAGracePeriod() async throws {
        shop.billingGracePeriodIsEnabled = false
        shop.shouldEnterBillingRetryOnRenewal = true
        _ = await plus.buy(.monthly)
        try shop.forceRenewalOfSubscription(productIdentifier: PlusStore.Plan.monthly.rawValue)
        try await Task.sleep(for: .seconds(1))
        let found = await plus.restore()
        XCTAssertFalse(found, "Nobody paid for this month")
        XCTAssertFalse(hasPlus)
    }

    func testRestoreFindsAPurchaseAndSaysWhenThereIsNone() async throws {
        var found = await plus.restore()
        XCTAssertFalse(found)
        _ = await plus.buy(.yearly)
        // A new phone: nothing remembered, only Apple's record.
        plus = PlusStore()
        until = nil
        plus.onChange = { [weak self] in self?.until = $0 }
        found = await plus.restore()
        XCTAssertTrue(found)
        XCTAssertTrue(hasPlus)
    }

    func testStoreOutOfReach() async throws {
        _ = await plus.buy(.yearly)
        try await shop.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let later = PlusStore()
        var laterUntil: Date?
        later.onChange = { laterUntil = $0 }
        later.start()
        try await wait("the failure") { later.couldNotLoad }
        XCTAssertNotNil(laterUntil, "a paying customer stays unlocked")
    }
}
