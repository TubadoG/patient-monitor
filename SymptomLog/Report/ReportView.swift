import SwiftUI
import SwiftData
import PDFKit

struct ReportView: View {
    @Query(sort: \Episode.start, order: .reverse) private var episodes: [Episode]
    @Query(sort: \BPReading.date, order: .reverse) private var readings: [BPReading]
    @Query(sort: \CycleDay.day) private var cycleDays: [CycleDay]

    private enum Range: Int, CaseIterable, Identifiable {
        case month = 30, quarter = 90, half = 180, all = 0
        var id: Int { rawValue }
        var label: String {
            switch self {
            case .month: "30 days"
            case .quarter: "90 days"
            case .half: "6 months"
            case .all: "All"
            }
        }
        var longLabel: String { self == .all ? "All entries" : "Last \(label)" }
    }

    @State private var range: Range = .quarter
    @State private var includeNumbness = true
    @State private var includeBP = true
    @State private var includeCycle = true
    @State private var pdfURL: URL?
    @State private var csvURLs: [URL] = []
    @State private var errorText: String?

    private var data: ReportData {
        let end = Date.now
        let earliest = [episodes.last?.start, readings.last?.date, cycleDays.first?.day].compactMap { $0 }.min() ?? end
        let start = range == .all
            ? Calendar.current.startOfDay(for: earliest)
            : Calendar.current.date(byAdding: .day, value: -range.rawValue, to: Calendar.current.startOfDay(for: end))!
        let interval = DateInterval(start: min(start, end), end: end)
        return ReportData(
            interval: interval,
            rangeLabel: range.longLabel,
            episodes: episodes.filter { interval.contains($0.start) },
            readings: readings.filter { interval.contains($0.date) },
            cycleDays: cycleDays.filter { interval.contains($0.day) },
            calc: CycleCalc(days: cycleDays),
            includeNumbness: includeNumbness,
            includeBP: includeBP,
            includeCycle: includeCycle
        )
    }

    /// Changes when the range, the sections, or the data change, so the files are made again.
    private var signature: String {
        let latest = [episodes.first?.start, readings.first?.date, cycleDays.last?.day].compactMap { $0?.timeIntervalSince1970 }
        return "\(range.rawValue)-\(includeNumbness)-\(includeBP)-\(includeCycle)-\(episodes.count)-\(readings.count)-\(cycleDays.count)-\(latest)"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Time range") {
                    Picker("Range", selection: $range) {
                        ForEach(Range.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                let d = data
                Section("Include") {
                    Toggle(isOn: $includeNumbness) { LabeledContent("Numbness episodes", value: "\(d.episodes.count)") }
                    Toggle(isOn: $includeBP) { LabeledContent("Blood pressure readings", value: "\(d.readings.count)") }
                    Toggle(isOn: $includeCycle) { LabeledContent("Cycle diary days", value: "\(d.cycleDays.filter { !$0.isEmpty }.count)") }
                }

                Section {
                    if let pdfURL {
                        NavigationLink("Preview PDF") { PDFPreview(url: pdfURL).navigationTitle("Preview") }
                        ShareLink(item: pdfURL) { Label("Share PDF report", systemImage: "square.and.arrow.up") }
                    }
                    if !csvURLs.isEmpty {
                        ShareLink(items: csvURLs) { Label("Share spreadsheets (CSV)", systemImage: "tablecells") }
                    }
                    if let errorText { Text(errorText).foregroundStyle(.red) }
                } footer: {
                    Text("Send the PDF to your doctor or family by Messages, Mail, or AirDrop. The CSV files open in Numbers or Excel.")
                }
            }
            .navigationTitle("Report")
            .task(id: signature) { build() }
        }
    }

    private func build() {
        do {
            let d = data
            pdfURL = try ReportBuilder.pdf(d)
            csvURLs = try ReportBuilder.csvFiles(d)
            errorText = nil
        } catch {
            errorText = "Could not create the report: \(error.localizedDescription)"
        }
    }
}

private struct PDFPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.document = PDFDocument(url: url)
        return v
    }

    func updateUIView(_ v: PDFView, context: Context) {
        v.document = PDFDocument(url: url)
    }
}
