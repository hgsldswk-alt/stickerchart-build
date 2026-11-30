import Foundation

struct Entitlement: Codable, Equatable {
    static let legacyTrialDays = 30
    private static let secondsPerDay: TimeInterval = 86_400

    var firstOpen: Date
    var trialClaimedAt: Date?
    var purchasedPro: Bool
    var trialDays: Int

    init(firstOpen: Date = Date(), trialDays: Int = 0) {
        self.firstOpen = firstOpen
        self.trialDays = trialDays
        purchasedPro = false
    }

    private enum CodingKeys: String, CodingKey {
        case firstOpen, trialClaimedAt, purchasedPro, trialDays
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        firstOpen = try values.decode(Date.self, forKey: .firstOpen)
        trialClaimedAt = try values.decodeIfPresent(Date.self, forKey: .trialClaimedAt)
        purchasedPro = try values.decode(Bool.self, forKey: .purchasedPro)
        trialDays = try values.decodeIfPresent(Int.self, forKey: .trialDays) ?? Self.legacyTrialDays
    }

    var trialStart: Date { min(firstOpen, trialClaimedAt ?? firstOpen) }
    var trialEnd: Date { trialStart.addingTimeInterval(Double(trialDays) * Self.secondsPerDay) }

    func hasPro(at now: Date) -> Bool {
        Launch.freePeriod || purchasedPro || remainingDays(at: now) > 0
    }

    func remainingDays(at now: Date) -> Int {
        guard trialDays > 0, now >= trialStart, now < trialEnd else { return 0 }
        return Int(ceil(trialEnd.timeIntervalSince(now) / Self.secondsPerDay))
    }

    mutating func restoreLegacyTrial(claimedAt date: Date) {
        trialClaimedAt = min(trialClaimedAt ?? date, date)
        if trialDays == 0 { trialDays = Self.legacyTrialDays }
    }
}
