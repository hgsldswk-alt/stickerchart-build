import Foundation

enum PremiumFeature: String, CaseIterable, Identifiable {
    case history, statistics, export, shareImage, shareCode, sync, theme, earlyReminder, widgetSize, widgetStyle, lockScreen

    static let freeHistoryDays = 30
    var id: String { rawValue }
    var title: String { L.t("premium." + rawValue) }

    private static var defaults: UserDefaults {
        Launch.testing ? .standard : UserDefaults(suiteName: Launch.group) ?? .standard
    }

    private var usedKey: String { "premium.used." + rawValue }
    private var armedKey: String { "premium.armed." + rawValue }

    var previewUsed: Bool { Self.defaults.bool(forKey: usedKey) }
    var previewArmed: Bool { !previewUsed && Self.defaults.bool(forKey: armedKey) }

    func consumePreview() {
        Self.defaults.set(true, forKey: usedKey)
        Self.defaults.removeObject(forKey: armedKey)
    }

    func armPreview() {
        Self.defaults.set(true, forKey: armedKey)
    }

    static var savedWidgetStyle: String? {
        get { defaults.string(forKey: "premium.widgetStyle") }
        set { defaults.set(newValue, forKey: "premium.widgetStyle") }
    }

    static func resetPreviews() {
        for feature in allCases {
            defaults.removeObject(forKey: feature.usedKey)
            defaults.removeObject(forKey: feature.armedKey)
        }
        savedWidgetStyle = nil
    }
}
