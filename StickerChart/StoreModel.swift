import Foundation
import StoreKit
import SwiftUI

@MainActor
final class StoreModel: ObservableObject {
    @Published var pro: Product?
    @Published var busy = false
    @Published private(set) var loading = false
    @Published var notice: String?
    private var observer: Task<Void, Never>?

    func start(_ update: @escaping (Bool?, Date?) async throws -> Void) {
        guard !Launch.testing, observer == nil else { return }
        observer = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                guard case .verified(let transaction) = result,
                      transaction.productType == .nonConsumable,
                      [Launch.proID, Launch.trialID].contains(transaction.productID) else { continue }
                let saved = await Self.entitlements()
                do {
                    try await update(transaction.productID == Launch.proID && transaction.revocationDate != nil ? false : saved.0, saved.1)
                    await transaction.finish()
                } catch { self?.notice = (error as? ChartError ?? .store).message }
            }
            self?.observer = nil
        }
    }

    func load() async {
        guard !Launch.testing, !loading, pro == nil else { return }
        loading = true
        defer { loading = false }
        do {
            notice = nil
            let products = try await Product.products(for: [Launch.proID])
            pro = products.first { $0.id == Launch.proID && $0.type == .nonConsumable }
            if pro == nil { notice = ChartError.store.message }
        } catch { self.notice = ChartError.store.message }
    }

    func buy(_ product: Product, update: (Bool?, Date?) async throws -> Void) async {
        guard !busy, product.id == Launch.proID else { return }
        busy = true
        notice = nil
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let transaction) = result, transaction.revocationDate == nil,
                      transaction.productType == .nonConsumable, transaction.productID == product.id else { throw ChartError.store }
                try await update(true, nil)
                await transaction.finish()
                notice = L.t("pay.received")
            case .pending: notice = L.t("pay.pending")
            case .userCancelled: break
            @unknown default: throw ChartError.store
            }
        } catch { self.notice = (error as? ChartError ?? .store).message }
    }

    func restore(_ update: (Bool?, Date?) async throws -> Void) async {
        guard !busy, !Launch.testing else { return }
        busy = true
        notice = nil
        defer { busy = false }
        do {
            try await AppStore.sync()
            let value = await Self.entitlements()
            try await update(value.0 ?? false, value.1)
            if value.0 == true {
                notice = L.t("pay.restored")
            } else {
                notice = L.t(value.1 != nil ? "pay.legacyRestored" : "pay.noPurchases")
            }
        } catch { self.notice = (error as? ChartError ?? .store).message }
    }

    func syncEntitlements(checkRevocation: Bool, _ update: (Bool?, Date?) async throws -> Void) async {
        guard !Launch.testing else { return }
        let value = await Self.entitlements(checkRevocation: checkRevocation)
        do { try await update(value.0, value.1) }
        catch { self.notice = (error as? ChartError ?? .store).message }
    }

    private static func entitlements(checkRevocation: Bool = true) async -> (Bool?, Date?) {
        var pro: Bool?
        var trial: Date?
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil,
                  transaction.productType == .nonConsumable else { continue }
            if transaction.productID == Launch.proID { pro = true }
            if transaction.productID == Launch.trialID { trial = transaction.originalPurchaseDate }
        }
        if checkRevocation, pro == nil, let latest = await StoreKit.Transaction.latest(for: Launch.proID),
           case .verified(let transaction) = latest, transaction.revocationDate != nil { pro = false }
        return (pro, trial)
    }
}
