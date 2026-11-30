import AppIntents
import WidgetKit

struct StickIntent: AppIntent {
    static var title: LocalizedStringResource = "Stick a sticker"
    static var isDiscoverable = false

    @Parameter(title: "Chart") var chartID: String
    @Parameter(title: "Widget access") var widgetAccess: String?

    init() {}
    init(chartID: String, feature: PremiumFeature? = nil) {
        self.chartID = chartID
        self.widgetAccess = feature?.rawValue
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard var state = Store.load(), let id = UUID(uuidString: chartID) else { return .result() }
        let feature = widgetAccess.flatMap(PremiumFeature.init(rawValue:))
        let hasPro = state.entitlement.hasPro(at: Date())
        if let feature, !hasPro, !feature.previewArmed { return .result() }
        guard let chart = state.charts.first(where: { $0.id == id }), chart.canStick(on: .today),
              state.stick(id, on: .today) != nil else { return .result() }
        try Store.save(state)
        if !hasPro { feature?.consumePreview() }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
