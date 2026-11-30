import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if !model.state.entitlement.purchasedPro {
                        Button { model.premiumPaywall = true } label: {
                            HeroCard {
                                HStack(spacing: 12) {
                                    IconBadge(symbol: "star.fill", color: Theme.paper)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(L.t("pay.title")).font(.title3.bold())
                                        Text(L.t("pay.once")).font(.subheadline)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(.plain).testID("settings.unlock")
                        .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                    IconRow(icon: "checkmark.seal.fill", color: Theme.grass) {
                        StatusPill(title: model.planStatus).testID("settings.status")
                    }
                }
                .listRowBackground(Theme.paper)

                Section {
                    Menu {
                        Button(L.t("appearance.default")) { model.setChartTheme(nil) }
                        ForEach(ChartAppearance.allCases) { style in
                            Button(style.title) {
                                guard model.state.chartTheme != style.rawValue else { return }
                                model.requestPremium(.theme) { model.setChartTheme(style.rawValue) }
                            }
                        }
                    } label: {
                        choice(.theme, icon: "paintpalette.fill", color: Theme.coral,
                               detail: model.state.chartTheme.flatMap(ChartAppearance.init(rawValue:))?.title ?? L.t("appearance.default"))
                    }.testID("settings.theme")
                    Menu {
                        Button(L.t("appearance.default")) { model.setWidgetStyle(nil) }
                        Button(L.t("widget.summary")) {
                            guard PremiumFeature.savedWidgetStyle == nil else { return }
                            model.requestPremium(.widgetStyle) { model.setWidgetStyle("summary") }
                        }
                    } label: {
                        choice(.widgetStyle, icon: "square.grid.2x2.fill", color: Theme.sky,
                               detail: PremiumFeature.savedWidgetStyle == nil ? L.t("appearance.default") : L.t("widget.summary"))
                    }.testID("settings.widgetStyle")
                    widgetOption(.widgetSize, icon: "rectangle.expand.vertical")
                    widgetOption(.lockScreen, icon: "lock.rectangle")
                } header: { sectionTitle("settings.appearance") } footer: {
                    Text(L.t("settings.widgetNote")).font(.footnote).foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.paper)

                Section {
                    if let c = model.current {
                        PremiumShareButton(feature: .sync, id: "settings.syncChart",
                                           item: L.t("transfer.syncHint") + "\n" + Transfer.code(for: c, progress: true)) {
                            IconRow(icon: "arrow.triangle.2.circlepath", color: Theme.sky) {
                                Text(L.f("settings.syncChart", c.displayTitle)).font(.headline)
                            }
                        }
                        IconRow(icon: "info.circle.fill", color: Theme.accentSoft) {
                            Text(L.t("settings.syncNote")).font(.footnote).foregroundStyle(Theme.muted)
                        }
                        PremiumShareButton(feature: .shareCode, id: "settings.sendChart",
                                           item: L.t("transfer.hint") + "\n" + Transfer.code(for: c)) {
                            IconRow(icon: "person.2.fill", color: Theme.grass) {
                                Text(L.f("settings.sendChart", c.displayTitle)).font(.headline)
                            }
                        }
                    }
                    ShareLink(item: L.t("settings.tellText") + " " + Launch.storeURL.absoluteString) {
                        IconRow(icon: "heart.fill", color: Theme.coral) {
                            Text(L.t("settings.tell")).font(.headline)
                        }
                    }
                } header: { sectionTitle("settings.share") }
                .listRowBackground(Theme.paper)

                if model.notificationsDenied {
                    Section {
                        IconRow(icon: "bell.slash.fill", color: Theme.coral) {
                            Text(L.t("settings.denied")).font(.footnote).testID("settings.denied")
                        }
                        Button {
                            if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                        } label: {
                            IconRow(icon: "gearshape.fill", color: Theme.accentSoft) {
                                Text(L.t("settings.openSettings")).font(.headline)
                            }
                        }
                    } header: { sectionTitle("settings.reminders") }
                    .listRowBackground(Theme.paper)
                }
                Section {
                    Link(destination: Launch.placeholderURL) {
                        IconRow(icon: "hand.raised.fill", color: Theme.sky) {
                            Text(L.t("settings.support")).font(.headline)
                        }
                    }
                    Link(destination: Self.feedbackURL) {
                        IconRow(icon: "envelope.fill", color: Theme.coral) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L.t("settings.feedback")).font(.headline)
                                Text("2522855586@qq.com").font(.footnote).foregroundStyle(Theme.muted)
                            }
                        }
                    }.testID("settings.feedback")
                } footer: {
                    Text(L.t("settings.privacy")).font(.footnote).foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.paper)
            }
            .listSectionSpacing(22)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .tint(Theme.accentDeep)
            .navigationTitle(L.t("settings.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L.t("action.done")) { model.route = nil }.testID("settings.done") } }
            .alert(L.t("settings.widgetInstructions"), isPresented: $showWidgetHelp) {
                Button(L.t("action.done"), role: .cancel) {}
            } message: {
                Text(L.t(widgetHelp == .lockScreen ? "widget.helpLock" : "widget.helpHome"))
            }
            .task(id: model.widgetRequest) {
                if let feature = model.widgetRequest {
                    model.widgetRequest = nil
                    model.prepareWidget(feature)
                }
            }
        }
    }

    @State private var showWidgetHelp = false
    @State private var widgetHelp = PremiumFeature.widgetSize

    private func sectionTitle(_ key: String) -> some View {
        Text(L.t(key)).font(.headline).foregroundStyle(Theme.muted).textCase(nil)
    }

    private func choice(_ feature: PremiumFeature, icon: String, color: Color, detail: String? = nil) -> some View {
        IconRow(icon: icon, color: color) {
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title).font(.headline)
                if let detail { Text(detail).font(.footnote).foregroundStyle(Theme.muted) }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
        }
    }

    private func widgetOption(_ feature: PremiumFeature, icon: String) -> some View {
        Button {
            if model.hasPro || feature.previewArmed {
                widgetHelp = feature
                showWidgetHelp = true
            } else {
                model.prepareWidget(feature)
            }
        } label: {
            choice(feature, icon: icon, color: Theme.grass,
                   detail: feature.previewArmed ? L.t("widget.ready") : nil)
        }.testID("settings." + feature.rawValue)
    }
}

extension SettingsView {
    static var feedbackURL: URL {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return URL(string: "mailto:2522855586@qq.com?subject=Sticker%20Chart%20" + version + "%20Feedback")!
    }
}
