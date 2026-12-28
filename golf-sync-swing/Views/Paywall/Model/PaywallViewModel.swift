//
//  PaywallViewModel.swift
//  golf-sync-swing
//
//  Owns the data + side-effects of the custom paywall: fetches the
//  RevenueCat offering, maps packages into PaywallPlan view models, runs
//  purchase + restore. The view stays dumb — it observes published state.
//

import Foundation
import Observation
import RevenueCat
import os

@Observable
final class PaywallViewModel {

    enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    enum PurchaseOutcome: Equatable {
        case succeeded(PurchaseRecord)
        case cancelled
        case failed(String)
    }

    enum RestoreOutcome: Equatable {
        case succeeded
        case noActiveEntitlement
        case failed(String)
    }

    private(set) var state: LoadState = .loading
    private(set) var plans: [PaywallPlan] = []
    var selectedPlanId: PaywallPlan.ID?

    let source: PaywallSource

    private let purchases: PurchasesType
    private let access: PurchaseService
    private var recordedPrice = false

    init(
        source: PaywallSource,
        purchases: PurchasesType = LivePurchases(),
        access: PurchaseService = .shared
    ) {
        self.source = source
        self.purchases = purchases
        self.access = access
    }

    // MARK: - Load

    func loadOffering() async {
        state = .loading
        plans = []
        selectedPlanId = nil
        do {
            guard let current = try await purchases.currentOffering() else {
                state = .failed(String(
                    localized: "No paywall offering configured.",
                    comment: "Paywall error banner when no subscription offering is set up on the server; tapping it retries"
                ))
                return
            }
            let mapped = await mapPlans(from: current)
            guard !mapped.isEmpty else {
                state = .failed(String(localized: "Couldn't load plans. Tap to retry."))
                return
            }
            plans = mapped
            selectedPlanId = mapped.first(where: { $0.kind == .annual })?.id ?? mapped.first?.id
            state = .ready
        } catch {
            AppLogger.general.error("Paywall: load offerings failed — \(error.localizedDescription)")
            state = .failed(String(
                localized: "Couldn't load plans. Tap to retry.",
                comment: "Paywall error banner when subscription plans fail to load, usually offline; tapping it retries"
            ))
        }
    }

    func priceBecameVisible(_ plan: PaywallPlan) {
        guard !recordedPrice, state == .ready, selectedPlan() != nil,
              !plan.package.storeProduct.localizedPriceString.isEmpty else { return }
        recordedPrice = true
        Analytics.shared.track(.paywallPriceShown(source: source))
    }

    // MARK: - Purchase

    func purchaseSelected() async -> PurchaseOutcome {
        guard let plan = selectedPlan() else {
            return .failed(String(
                localized: "No plan selected.",
                comment: "Paywall toast when the buy button is tapped before choosing a subscription plan"
            ))
        }
        do {
            let result = try await purchases.purchase(package: plan.package)
            if result.userCancelled { return .cancelled }
            guard access.apply(result.customerInfo) else {
                AppDiagnostics.report(.purchase)
                return .failed(String(
                    localized: "Premium isn’t active yet. Try Restore Purchases.",
                    comment: "The store returned without granting access. Do not suggest buying again."
                ))
            }
            return .succeeded(purchaseRecord(for: plan, customerInfo: result.customerInfo))
        } catch {
            AppDiagnostics.report(.purchase, error)
            AppLogger.general.error("Paywall: purchase failed — \(error.localizedDescription)")
            return .failed(String(
                localized: "Couldn't complete purchase.",
                comment: "Paywall toast when the App Store purchase fails for any reason other than the user cancelling"
            ))
        }
    }

    private func purchaseRecord(for plan: PaywallPlan, customerInfo: CustomerInfo) -> PurchaseRecord {
        let product = plan.package.storeProduct
        let isTrial = customerInfo.entitlements[PurchaseService.entitlementID]?.periodType == .trial
        return PurchaseRecord(
            productId: product.productIdentifier,
            plan: plan.kind.analyticsName,
            price: NSDecimalNumber(decimal: product.price).doubleValue,
            currency: product.currencyCode ?? "USD",
            isTrial: isTrial
        )
    }

    // MARK: - Restore

    func restore() async -> RestoreOutcome {
        do {
            let info = try await purchases.restorePurchases()
            return access.apply(info) ? .succeeded : .noActiveEntitlement
        } catch {
            AppDiagnostics.report(.restore, error)
            AppLogger.general.error("Paywall: restore failed — \(error.localizedDescription)")
            return .failed(String(
                localized: "Restore failed. Check your connection.",
                comment: "Paywall toast when restoring previous purchases fails due to a network or App Store error"
            ))
        }
    }

    // MARK: - Helpers

    func selectedPlan() -> PaywallPlan? {
        plans.first(where: { $0.id == selectedPlanId })
    }

    private func mapPlans(from offering: Offering) async -> [PaywallPlan] {
        let lifetime = offering.lifetime
        let annual = offering.annual
        let weekly = offering.weekly
        let eligibility = await trialEligibility(for: [annual, weekly].compactMap { $0 })

        var built: [PaywallPlan] = []
        if let lifetime {
            built.append(.lifetime(from: lifetime))
        }
        if let annual {
            let eligible = eligibility[annual.storeProduct.productIdentifier] ?? true
            built.append(.annual(from: annual, weekly: weekly, trialEligible: eligible))
        }
        if let weekly {
            let eligible = eligibility[weekly.storeProduct.productIdentifier] ?? true
            built.append(.weekly(from: weekly, trialEligible: eligible))
        }
        return built
    }

    private func trialEligibility(for packages: [Package]) async -> [String: Bool] {
        let ids = packages.map { $0.storeProduct.productIdentifier }
        guard !ids.isEmpty else { return [:] }
        let dict = await purchases.checkTrialOrIntroDiscountEligibility(productIdentifiers: ids)
        var out: [String: Bool] = [:]
        for id in ids {
            out[id] = dict[id]?.status == .eligible
        }
        return out
    }
}

// MARK: - Purchases protocol seam (testability)

protocol PurchasesType: Sendable {
    func currentOffering() async throws -> Offering?
    func purchase(package: Package) async throws -> PurchaseResultData
    func restorePurchases() async throws -> CustomerInfo
    func checkTrialOrIntroDiscountEligibility(
        productIdentifiers: [String]
    ) async -> [String: IntroEligibility]
}

struct LivePurchases: PurchasesType {

    func currentOffering() async throws -> Offering? {
        guard Purchases.isConfigured else { throw CancellationError() }
        return try await Purchases.shared.offerings().current
    }

    func purchase(package: Package) async throws -> PurchaseResultData {
        guard Purchases.isConfigured else { throw CancellationError() }
        return try await Purchases.shared.purchase(package: package)
    }

    func restorePurchases() async throws -> CustomerInfo {
        guard Purchases.isConfigured else { throw CancellationError() }
        return try await Purchases.shared.restorePurchases()
    }

    func checkTrialOrIntroDiscountEligibility(
        productIdentifiers: [String]
    ) async -> [String: IntroEligibility] {
        guard Purchases.isConfigured else { return [:] }
        return await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: productIdentifiers)
    }
}

// MARK: - Purchase analytics payload

/// What the view needs to emit revenue analytics for a completed purchase.
/// Decouples CustomPaywallView from RevenueCat: the view never touches a Package.
struct PurchaseRecord: Equatable {
    let productId: String
    let plan: String        // "annual" / "weekly" / "lifetime"
    let price: Double
    let currency: String
    let isTrial: Bool        // true = free trial started, no revenue yet
}

private extension PaywallPlan.Kind {
    var analyticsName: String {
        switch self {
        case .lifetime: return "lifetime"
        case .annual: return "annual"
        case .weekly: return "weekly"
        }
    }
}
