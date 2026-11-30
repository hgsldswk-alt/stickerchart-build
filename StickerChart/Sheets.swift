import SwiftUI
import UIKit
import Charts
import UniformTypeIdentifiers

struct CelebrateView: View {
    @EnvironmentObject private var model: AppModel
    let id: UUID
    @State private var sharing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let c = model.chart(id) {
                    VStack(spacing: 20) {
                        HeroCard {
                            VStack(spacing: 12) {
                                HStack(spacing: 8) {
                                    ForEach(Array(c.stickers.suffix(3).enumerated()), id: \.offset) { _, sticker in
                                        Image(StickerArtwork.name(for: sticker.symbol))
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 46, height: 46)
                                            .accessibilityHidden(true)
                                    }
                                }
                                Text(c.forOther ? L.f("celebrate.titleWho", c.whoName, c.goal) : L.f("celebrate.title", c.goal))
                                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .testID("celebrate.title")
                                StatusPill(title: L.f("celebrate.reward", reward(c)), color: Theme.paper)
                                    .multilineTextAlignment(.center)
                                if let first = c.stickers.first?.day {
                                    Text(L.f("celebrate.span", first.label, max(1, first.days(until: c.completedOn ?? model.today) + 1)))
                                        .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        PrimaryButton(title: L.t("celebrate.redeem"), id: "celebrate.redeem", icon: "checkmark") {
                            model.route = nil
                            model.redeem(id, again: false)
                        }
                        VStack(spacing: 10) {
                            SecondaryButton(title: L.t("celebrate.share"), id: "celebrate.share", icon: "square.and.arrow.up") { sharing = true }
                            SecondaryButton(title: L.t("celebrate.again"), id: "celebrate.again", icon: "arrow.clockwise") {
                                guard model.canRedeemAgain else { model.premiumPaywall = true; return }
                                model.route = nil
                                model.redeem(id, again: true)
                            }
                        }
                        Text(c.forOther ? L.f("celebrate.noteWho", c.whoName) : L.t("celebrate.note")).font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    }
                    .padding(20)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { TextAction(title: L.t("action.close"), id: "celebrate.close") { model.route = nil } } }
            .navigationDestination(isPresented: $sharing) {
                if let c = model.chart(id) { ShareCardView(chart: c) }
            }
        }
        .presentationDetents([.large])
    }

    private func reward(_ c: Chart) -> String { c.rewardText }
}

struct ShareCardView: View {
    let chart: Chart
    @State private var image: UIImage?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ShareCard(chart: chart).testID("share.card")
                if let image {
                    PremiumShareButton(feature: .shareImage, id: "share.image", item: image) {
                        ActionLabel(title: L.t("share.image"), icon: "square.and.arrow.up")
                    }
                }
                PremiumShareButton(feature: .shareCode, id: "share.code",
                                   item: L.t("transfer.hint") + "\n" + Transfer.code(for: chart)) {
                    ActionLabel(title: L.t("share.code"), icon: "person.2", primary: false)
                }
                Text(L.t("share.codeNote")).font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
            .padding(18)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.t("share.title")).navigationBarTitleDisplayMode(.inline)
        .task {
            let r = ImageRenderer(content: ShareCard(chart: chart).frame(width: 360))
            r.scale = 3
            image = r.uiImage
        }
    }
}

struct ShareCard: View {
    let chart: Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image("achievementRosette")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            if chart.forOther && chart.full {
                Label(L.f("share.forWho", chart.whoName), systemImage: "rosette")
                    .font(.title3.weight(.heavy)).foregroundStyle(Theme.accentDeep).testID("share.forWho")
            }
            HStack {
                Text(chart.displayTitle).font(.title2.bold()).lineLimit(2)
                Spacer(minLength: 8)
                Text("\(chart.count)/\(chart.goal)")
                    .font(.system(.headline, design: .rounded, weight: .bold)).monospacedDigit()
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Theme.accentSoft, in: Capsule())
            }
            ChartGrid(chart: chart, spacing: 5, highlightNext: false)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(chart.full ? L.f("share.rewardDone", rewardText) : L.f("share.rewardGoal", rewardText))
                        .font(.subheadline.weight(.bold))
                    Text(L.t("app.name") + " " + Launch.hashtag).font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                if let qr = QR.image(Launch.storeURL.absoluteString) {
                    Image(uiImage: qr).interpolation(.none).resizable().frame(width: 58, height: 58)
                        .padding(4).background(.white).accessibilityHidden(true)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 20).fill(Theme.paper)
                .shadow(color: Theme.ink.opacity(0.07), radius: 12, x: 0, y: 4)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.heroGradient, lineWidth: 3).allowsHitTesting(false)
        }
    }

    private var rewardText: String { chart.rewardText }
}

struct WallView: View {
    @EnvironmentObject private var model: AppModel
    @State private var picked: UUID?
    @State private var showingFullHistory = false
    @State private var showingStats = false
    @State private var exporting = false
    @State private var report: HistoryReport?

    private var charts: [Chart] {
        model.state.visibleWall(on: model.today, hasPro: model.hasPro || showingFullHistory)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(L.f("wall.count", charts.count, charts.reduce(0) { $0 + $1.count }))
                        .font(.headline).foregroundStyle(Theme.muted).testID("wall.count")
                    if !model.hasPro && !showingFullHistory {
                        Text(L.f("wall.since", model.today.adding(days: 1 - PremiumFeature.freeHistoryDays).label))
                            .font(.footnote).foregroundStyle(Theme.muted)
                        SecondaryButton(title: PremiumFeature.history.title, id: "wall.history", icon: "clock.arrow.circlepath") {
                            model.requestPremium(.history) {
                                showingFullHistory = true
                                model.finishPremiumUse(.history)
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        Button {
                            model.requestPremium(.statistics) {
                                showingStats = true
                                model.finishPremiumUse(.statistics)
                            }
                        } label: {
                            IconTile(title: PremiumFeature.statistics.title, icon: "chart.bar.fill", color: Theme.sky)
                        }.buttonStyle(.plain).testID("wall.statistics")
                        Button {
                            model.requestPremium(.export) {
                                report = HistoryReport(charts: model.state.wall)
                                exporting = true
                            }
                        } label: {
                            IconTile(title: PremiumFeature.export.title, icon: "square.and.arrow.up", color: Theme.grass)
                        }.buttonStyle(.plain).testID("wall.export")
                    }
                    .disabled(model.state.wall.isEmpty)
                    if charts.isEmpty {
                        VStack(spacing: 14) {
                            Image("achievementRosette")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 72, height: 72)
                                .accessibilityHidden(true)
                            Text(L.t("wall.empty")).font(.body).foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center).testID("wall.empty")
                            PrimaryButton(title: L.t("action.done"), id: "wall.empty.done", icon: "checkmark") {
                                model.route = nil
                            }
                        }
                        .frame(maxWidth: .infinity).card()
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(Array(charts.enumerated()), id: \.element.id) { i, c in
                                Button { picked = c.id } label: {
                                    VStack(alignment: .leading, spacing: 8) {
                                        IconRow(icon: "rosette", color: Theme.sticker(i)) {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(c.displayTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                                                if let d = c.completedOn { Text(d.label).font(.caption2).foregroundStyle(Theme.muted) }
                                            }
                                        }
                                        StatusPill(title: "\(c.count)/\(c.goal)", color: Theme.accentSoft)
                                        ChartGrid(chart: c, spacing: 3, highlightNext: false, compact: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading).card(16).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).testID("wall.item.\(i)")
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(L.t("wall.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L.t("action.done")) { model.route = nil }.testID("wall.done") } }
            .navigationDestination(item: $picked) { id in
                if let c = model.chart(id) { ShareCardView(chart: c) }
            }
            .navigationDestination(isPresented: $showingStats) {
                RewardStatistics(charts: model.state.wall)
            }
            .fileExporter(isPresented: $exporting, document: report, contentType: .commaSeparatedText,
                          defaultFilename: "Sticker Chart") { result in
                if case .success = result { model.finishPremiumUse(.export) }
            }
        }
    }
}

private struct RewardStatistics: View {
    let charts: [Chart]

    private struct Month: Identifiable {
        let month: String
        let stickers: Int
        var id: String { month }
    }

    private var totals: [Month] {
        let groups = Dictionary(grouping: charts) {
            String(($0.completedOn ?? $0.stickers.last?.day ?? Day($0.created)).iso.prefix(7))
        }
        return groups.keys.sorted().suffix(12).map { month in
            Month(month: month, stickers: (groups[month] ?? []).reduce(0) { $0 + $1.count })
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(L.t("wall.monthlyStickers")).font(.headline)
                Charts.Chart {
                    ForEach(totals) { row in
                        BarMark(x: .value(L.t("wall.month"), row.month),
                                y: .value(L.t("wall.stickers"), row.stickers))
                            .foregroundStyle(Theme.accentDeep)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisTick()
                        AxisValueLabel()
                    }
                }
                .frame(height: 220)
            }.card().padding(18)
        }
        .navigationTitle(PremiumFeature.statistics.title)
        .background(Theme.background.ignoresSafeArea())
    }
}

struct MilestoneView: View {
    @EnvironmentObject private var model: AppModel
    let kind: String

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HeroCard {
                    VStack(spacing: 10) {
                        Image("milestoneMedal")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 82, height: 82)
                            .accessibilityHidden(true)
                        Text(L.f("milestone.hundred", model.state.totalStuck))
                            .font(.system(.title, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
                            .testID("milestone.title")
                        Text(L.t("milestone.note")).font(.subheadline).foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
                ShareLink(item: L.f("milestone.share", model.state.totalStuck, Launch.hashtag) + "\n" + Launch.storeURL.absoluteString) {
                    ActionLabel(title: L.t("milestone.tell"), icon: "square.and.arrow.up")
                }.testID("milestone.share")
                SecondaryButton(title: L.t("action.close"), id: "milestone.close") { model.route = nil }
            }
            .padding(20)
        }
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }
}
