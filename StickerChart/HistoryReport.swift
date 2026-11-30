import SwiftUI
import UniformTypeIdentifiers

struct HistoryReport: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }
    private let data: Data

    init(charts: [Chart]) {
        let headers = ["editor.section.chart", "wall.person", "wall.reward", "wall.completed", "wall.stickers"].map(L.t)
        let rows = charts.map { chart in
            let day = chart.completedOn ?? chart.stickers.last?.day ?? Day(chart.created)
            return [chart.baseTitle, chart.whoName, chart.rewardText, day.iso, String(chart.count)]
        }
        let csv = ([headers] + rows).map { $0.map(Self.field).joined(separator: ",") }.joined(separator: "\r\n")
        data = Data(("\u{FEFF}" + csv).utf8)
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }

    private static func field(_ value: String) -> String {
        let first = value.trimmingCharacters(in: .whitespacesAndNewlines).first
        let needsPrefix = first.map { "=+-@".contains($0) } ?? false
        let text = (needsPrefix ? "'" : "") + value
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
