import SwiftUI
import StoreKit
import UIKit

enum ChartAppearance: String, CaseIterable, Identifiable {
    case rose, mint, blue

    var id: String { rawValue }
    var title: String { L.t("appearance." + rawValue) }

    static func gradient(_ rawValue: String?) -> LinearGradient {
        guard let theme = rawValue.flatMap(Self.init(rawValue:)) else { return Theme.heroGradient }
        let color: Color
        switch theme {
        case .rose: color = Theme.coral
        case .mint: color = Theme.grass
        case .blue: color = Theme.sky
        }
        return LinearGradient(colors: [color, Theme.paper], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension AppModel {
    var planStatus: String {
        if state.entitlement.purchasedPro { return L.t("pay.owned") }
        let days = state.entitlement.remainingDays(at: now)
        return days > 0 ? L.f("pay.legacyDays", days) : L.t("pay.free")
    }
}

struct PremiumGate: ViewModifier {
    @EnvironmentObject private var model: AppModel

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $model.premiumPaywall) {
                PaywallView(store: model.purchases) { model.premiumPaywall = false }
                    .environmentObject(model)
            }
            .alert(L.t("premium.preview"), isPresented: Binding(
                get: { model.premiumOffer != nil },
                set: { _ in }
            ), presenting: model.premiumOffer) { feature in
                Button(L.t("premium.continue")) { model.confirmPremiumPreview(feature) }
                Button(L.t("action.cancel"), role: .cancel) { model.cancelPremiumPreview() }
            } message: { feature in
                Text(feature.title)
            }
    }
}

struct PaywallView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var store: StoreModel
    var firstLaunch = false
    let close: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HeroCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Image("achievementRosette")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 76, height: 76)
                                .frame(maxWidth: .infinity)
                                .accessibilityHidden(true)
                            Text(L.t("pay.title")).font(.system(.largeTitle, design: .rounded, weight: .bold))
                                .accessibilityAddTraits(.isHeader)
                            Text(L.t("pay.subtitle")).font(.subheadline)
                            StatusPill(title: model.planStatus, color: Theme.paper).testID("paywall.status")
                        }
                    }
                    comparison
                    VStack(alignment: .leading, spacing: 14) {
                        benefit("charts", icon: "square.stack.3d.up.fill", color: Theme.accent)
                        benefit("insights", icon: "chart.bar.fill", color: Theme.sky)
                        benefit("exports", icon: "square.and.arrow.up", color: Theme.grass)
                        benefit("widgets", icon: "rectangle.on.rectangle", color: Theme.coral)
                        benefit("reminders", icon: "bell.badge.fill", color: Theme.accentSoft)
                        benefit("themes", icon: "paintpalette.fill", color: Theme.sky)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).card()
                    if let notice = store.notice {
                        Text(notice).font(.footnote).testID("paywall.notice")
                    }
                }
                .padding(18)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { purchaseControls }
            .background(Theme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    TextAction(title: L.t("action.close"), id: "paywall.close", icon: "xmark", action: close)
                }
            }
            .task { await store.load() }
        }
    }

    private var purchaseControls: some View {
        VStack(spacing: 4) {
            if !model.state.entitlement.purchasedPro {
                if let product = store.pro {
                    buyButton(price: product.displayPrice) {
                        Task { await store.buy(product, update: model.applyPurchase) }
                    }
                    .disabled(store.busy)
                } else if Launch.testing {
                    buyButton(price: "US$2.99") {}.disabled(true)
                } else {
                    SecondaryButton(title: L.t("pay.load"), id: "paywall.load", icon: "arrow.clockwise") {
                        Task { await store.load() }
                    }
                    .disabled(store.loading || store.busy)
                }
            }
            Text(L.t("pay.noSubscription")).font(.footnote).foregroundStyle(Theme.muted)
            if store.busy || store.loading { ProgressView() }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { footerActions }
                VStack(spacing: 0) { footerActions }
            }
        }
        .padding(.horizontal, 18).padding(.top, 10)
        .background(Theme.paper.shadow(color: Theme.ink.opacity(0.07), radius: 12, x: 0, y: -4))
    }

    @ViewBuilder private var footerActions: some View {
        TextAction(title: L.t("pay.restore"), id: "paywall.restore") {
            Task { await store.restore(model.applyPurchase) }
        }
        .disabled(store.busy)
        if firstLaunch {
            TextAction(title: L.t("pay.continueFree"), id: "paywall.continueFree", action: close)
        }
    }

    private func buyButton(price: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Label(L.f("pay.buy", price), systemImage: "lock.open.fill").font(.headline)
                Text(L.t("pay.once")).font(.caption)
            }
            .multilineTextAlignment(.center)
            .padding(.vertical, 6).padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(.white)
            .background(Theme.accentDeep, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain).testID("paywall.buy")
    }

    private var comparison: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 9) {
            GridRow {
                Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                Text(L.t("pay.free")).fontWeight(.semibold)
                Text(L.t("pay.premium")).fontWeight(.bold).foregroundStyle(Theme.accentDeep)
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            comparisonRow("pay.charts", L.f("pay.freeCharts", Launch.freeLimit), "pay.unlimited")
            comparisonRow("premium.history", L.t("pay.recent"), "pay.fullHistory")
            comparisonRow("pay.widget", L.t("pay.basicWidget"), "pay.allWidgets")
            comparisonRow("settings.reminders", L.t("pay.basic"), "pay.advanced")
        }
        .font(.footnote)
        .frame(maxWidth: .infinity).card()
    }

    private func comparisonRow(_ key: String, _ free: String, _ premium: String) -> some View {
        GridRow {
            Text(L.t(key)).gridColumnAlignment(.leading)
            Text(free).foregroundStyle(Theme.muted).accessibilityLabel(L.t("pay.free") + " " + free)
            Text(L.t(premium)).fontWeight(.semibold).foregroundStyle(Theme.accentDeep)
                .accessibilityLabel(L.t("pay.premium") + " " + L.t(premium))
        }
    }

    private func benefit(_ key: String, icon: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(color, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("pay." + key + ".title")).font(.headline)
                Text(L.t("pay." + key + ".benefit")).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }
}

struct PremiumShareButton<Label: View>: View {
    @EnvironmentObject private var model: AppModel
    @State private var sharing = false
    let feature: PremiumFeature
    let id: String
    let item: Any
    @ViewBuilder var label: Label

    var body: some View {
        Button {
            model.requestPremium(feature) { sharing = true }
        } label: { label }
        .testID(id)
        .sheet(isPresented: $sharing) {
            ActivityShare(item: item) {
                model.finishPremiumUse(feature)
            }
        }
    }
}

private struct ActivityShare: UIViewControllerRepresentable {
    let item: Any
    let completed: () -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, success, _, _ in
            if success { Task { @MainActor in completed() } }
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
