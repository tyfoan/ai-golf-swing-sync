import RevenueCat
import XCTest
@testable import golf_sync_swing

@MainActor
final class PaywallOutcomeTests: XCTestCase {
    func testMissingOrInactiveAccessIsNotAConversion() async {
        for active in [nil, false] as [Bool?] {
            let model = PaywallViewModel(source: .featureGate, purchases: StoreResponse(active: active), access: PurchaseService())
            await model.loadOffering()
            XCTAssertNotNil(model.selectedPlan())
            guard case .failed = await model.purchaseSelected() else {
                return XCTFail("A store response without Premium must not dismiss the paywall as purchased")
            }
        }
    }

    func testCancellationNeverAwardsAccessAndSuccessPublishesItBeforeDismissal() async {
        let access = PurchaseService()
        let cancelled = PaywallViewModel(source: .featureGate,
            purchases: StoreResponse(active: true, cancelled: true), access: access)
        await cancelled.loadOffering()
        let outcome = await cancelled.purchaseSelected()
        XCTAssertEqual(outcome, .cancelled)
        XCTAssertFalse(access.isPremium)

        let active = PaywallViewModel(source: .featureGate, purchases: StoreResponse(active: true), access: access)
        await active.loadOffering()
        guard case .succeeded(let record) = await active.purchaseSelected() else { return XCTFail() }
        XCTAssertFalse(record.isTrial)
        XCTAssertTrue(access.isPremium)
    }
}

private struct StoreResponse: golf_sync_swing.PurchasesType {
    let active: Bool?
    var cancelled = false

    func currentOffering() async throws -> Offering? {
        let product = TestStoreProduct(localizedTitle: "Lifetime", price: 4, currencyCode: "EUR",
            localizedPriceString: "€4", productIdentifier: "golf.lifetime", productType: .nonConsumable,
            localizedDescription: "Lifetime", locale: Locale(identifier: "en_IE"))
        let package = Package(identifier: "$rc_lifetime", packageType: .lifetime,
            storeProduct: product.toStoreProduct(), offeringIdentifier: "main", webCheckoutUrl: nil)
        return Offering(identifier: "main", serverDescription: "Test", availablePackages: [package], webCheckoutUrl: nil)
    }

    func purchase(package: Package) async throws -> PurchaseResultData {
        (nil, try await restorePurchases(), cancelled)
    }

    func restorePurchases() async throws -> CustomerInfo {
        let key = PurchaseService.entitlementID
        let rights = active.map { [key: EntitlementInfo(identifier: key, isActive: $0, willRenew: false,
            periodType: .normal, store: .appStore, productIdentifier: "golf.lifetime",
            isSandbox: true, ownershipType: .purchased)] } ?? [:]
        return CustomerInfo(entitlements: EntitlementInfos(entitlements: rights), requestDate: Date(),
            firstSeen: Date(), originalAppUserId: "local-test")
    }

    func checkTrialOrIntroDiscountEligibility(productIdentifiers: [String]) async -> [String: IntroEligibility] { [:] }
}
