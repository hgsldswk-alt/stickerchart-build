import AppIntents
import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let today: Day
    let chart: Chart?
    var feature: PremiumFeature? = nil
    var locked = false
    var summary = false
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        var c = Chart()
        c.title = L.t("widget.sample")
        c.goal = 10
        for k in 1...4 { c.stickers.append(c.nextSticker(on: Day.today.adding(days: -k))) }
        return Entry(date: Date(), today: .today, chart: c)
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let next = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400)).addingTimeInterval(30)
        let state = Store.load() ?? AppState()
        let end = state.entitlement.trialEnd
        let refresh = state.entitlement.purchasedPro || end <= Date() ? next : min(next, end)
        completion(Timeline(entries: [entry(in: context, state: state)], policy: .after(refresh)))
    }

    private func entry(in context: Context, state: AppState? = nil) -> Entry {
        let state = state ?? Store.load() ?? AppState()
        let date = Date()
        let pro = state.entitlement.hasPro(at: date)
        let feature: PremiumFeature?
        switch context.family {
        case .accessoryCircular, .accessoryRectangular: feature = .lockScreen
        case .systemMedium, .systemLarge: feature = .widgetSize
        default: feature = nil
        }
        let locked = !pro && feature.map { !$0.previewArmed } == true
        let summary = PremiumFeature.savedWidgetStyle == "summary" && (pro || PremiumFeature.widgetStyle.previewUsed)
        return Entry(date: date, today: .today, chart: locked ? nil : state.currentChart,
                     feature: feature, locked: locked, summary: summary)
    }
}

struct WidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .accessoryCircular || family == .accessoryRectangular {
                accessory
            } else {
                home
            }
        }
        .containerBackground(for: .widget) {
            if family != .accessoryCircular && family != .accessoryRectangular { Theme.background }
        }
        .widgetURL(destination)
    }

    private var destination: URL {
        if entry.locked, let feature = entry.feature,
           let url = URL(string: Launch.openURL.absoluteString + "/" + feature.rawValue) { return url }
        return Launch.openURL
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 6) {
            if entry.locked {
                Image(systemName: "lock.fill").font(.title2).accessibilityHidden(true)
                Text(entry.feature?.title ?? L.t("pay.title")).font(.headline)
                Link(destination: destination) { label(L.t("widget.unlock"), icon: "arrow.up.right") }
            } else if let c = entry.chart {
                HStack {
                    Text(c.displayTitle).font(.caption.weight(.bold)).lineLimit(1)
                    Spacer(minLength: 2)
                    Text("\(c.count)/\(c.goal)")
                        .font(.system(.caption2, design: .rounded, weight: .bold)).monospacedDigit()
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.accentSoft, in: Capsule())
                }
                if entry.summary {
                    ProgressView(value: Double(c.count), total: Double(max(c.goal, c.count)))
                        .tint(Theme.accentDeep)
                } else {
                    ChartGrid(chart: preview(c), spacing: family == .systemSmall ? 3 : 4, compact: true, columnsOverride: family == .systemSmall ? 5 : 10)
                }
                Spacer(minLength: 0)
                if c.full {
                    Link(destination: Launch.openURL) { label(L.t("widget.full"), icon: "gift.fill") }
                } else if c.canStick(on: entry.today) {
                    Button(intent: StickIntent(chartID: c.id.uuidString, feature: entry.feature)) {
                        label(L.t("action.stick"), icon: "star.fill")
                    }.buttonStyle(.plain)
                } else {
                    StatusPill(title: L.t("widget.doneToday"), color: Theme.accentSoft)
                        .frame(maxWidth: .infinity, minHeight: 28)
                }
            } else {
                VStack(spacing: 5) {
                    Image("starterStickerSheet")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 46, height: 46)
                        .accessibilityHidden(true)
                    Text(L.t("widget.empty")).font(.caption).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                    Link(destination: Launch.openURL) { label(L.t("widget.open"), icon: "arrow.up.right") }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(Theme.ink)
    }

    @ViewBuilder private var accessory: some View {
        if let chart = entry.chart {
            if chart.canStick(on: entry.today) {
                Button(intent: StickIntent(chartID: chart.id.uuidString, feature: entry.feature)) {
                    accessoryLabel(chart, icon: "star.fill")
                }.buttonStyle(.plain).accessibilityLabel(L.t("action.stick"))
            } else {
                accessoryLabel(chart, icon: chart.full ? "gift.fill" : "checkmark")
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: entry.locked ? "lock.fill" : "star.fill")
                if family == .accessoryRectangular {
                    Text(L.t(entry.locked ? "pay.title" : "widget.empty")).font(.caption)
                }
            }
        }
    }

    @ViewBuilder private func accessoryLabel(_ chart: Chart, icon: String) -> some View {
        if family == .accessoryCircular {
            Gauge(value: Double(chart.count), in: 0...Double(max(chart.goal, chart.count))) {
                Image(systemName: icon)
            }.gaugeStyle(.accessoryCircular)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Label(chart.displayTitle, systemImage: icon).font(.headline).lineLimit(1)
                Text(L.f("chart.progress", chart.count, chart.goal)).font(.caption)
            }
        }
    }

    private func preview(_ c: Chart) -> Chart {
        let size = family == .systemSmall ? 10 : family == .systemLarge ? 40 : 20
        guard c.goal > size else { return c }
        var p = c
        let start = min(max(0, c.count - size / 2), c.goal - size)
        p.stickers = Array(c.stickers.dropFirst(start))
        p.goal = size
        p.midAt = c.midAt.map { $0 - start }.flatMap { $0 >= 1 && $0 <= size ? $0 : nil }
        return p
    }

    private func label(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon).font(.caption.weight(.bold)).foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 28).background(Theme.accent, in: RoundedRectangle(cornerRadius: 9))
    }
}

@main
struct StickerChartWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Launch.widgetKind, provider: Provider()) { WidgetView(entry: $0) }
            .configurationDisplayName(L.t("widget.title"))
            .description(L.t("widget.desc"))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}
