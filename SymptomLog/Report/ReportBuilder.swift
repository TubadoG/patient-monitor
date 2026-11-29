import SwiftUI
import UIKit

struct ReportData {
    let interval: DateInterval
    let rangeLabel: String
    let episodes: [Episode]
    let readings: [BPReading]
    let cycleDays: [CycleDay]
    let calc: CycleCalc
    let includeNumbness: Bool
    let includeBP: Bool
    let includeCycle: Bool

    var periodStarts: [Date] { calc.starts.filter { interval.contains($0) } }
}

@MainActor
enum ReportBuilder {
    // MARK: PDF

    static func pdf(_ data: ReportData) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Symptom Log Report.pdf")
        let bytes = PDFWriter().render { w in
            w.text("Symptom Log Report", font: .systemFont(ofSize: 22, weight: .bold))
            w.text("\(data.rangeLabel): \(day(data.interval.start)) to \(day(data.interval.end))", font: .systemFont(ofSize: 12), color: .darkGray)
            w.text("Created \(Date.now.formatted(date: .abbreviated, time: .shortened)). Personal log, not a medical record.", font: .systemFont(ofSize: 10), color: .gray)
            w.space(14)

            if data.includeNumbness { numbness(data, w) }
            if data.includeBP { bloodPressure(data, w) }
            if data.includeCycle { cycle(data, w) }
        }
        try bytes.write(to: url, options: .atomic)
        return url
    }

    private static func numbness(_ data: ReportData, _ w: PDFWriter) {
        let eps = data.episodes.sorted { $0.start > $1.start }
        w.heading("Numbness episodes")
        guard !eps.isEmpty else {
            w.text("None in this range.", color: .gray)
            w.space(12)
            return
        }
        let areas = eps.flatMap(\.areas)
        w.bullet("\(eps.count) episodes")
        let sides = Dictionary(grouping: eps, by: \.sideText).map { "\($0.key) \($0.value.count)" }.sorted()
        w.bullet("By side: " + sides.joined(separator: ", "))
        if let top = topCounts(areas.map(\.region.label), limit: 6) { w.bullet("Most common areas: \(top)") }
        let episodeFeelings = eps.flatMap { e in Feeling.allCases.filter { f in e.areas.contains { $0.feelings.contains(f) } } }
        if let top = topCounts(episodeFeelings.map(\.label), limit: 6) { w.bullet("Most common sensations (episodes): \(top)") }
        if let top = topCounts(eps.map(\.trigger).filter { $0 != .unknown }.map(\.label), limit: 4) { w.bullet("Most common triggers: \(top)") }
        let cycleDays = eps.compactMap { data.calc.cycleDay(for: $0.start) }.sorted()
        if !cycleDays.isEmpty { w.bullet("Cycle day of each episode: " + cycleDays.map(String.init).joined(separator: ", ")) }
        w.space(8)

        // Heat map
        let map = BodyHeatMap(counts: BodyHeatMap.counts(for: eps))
            .frame(width: 300, height: 320)
            .padding(8)
            .background(Color.white)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: map)
        renderer.scale = 3
        if let img = renderer.uiImage {
            w.text("Where it happened (darker = more often)", font: .systemFont(ofSize: 11, weight: .semibold))
            w.image(img, width: 260)
        }

        for e in eps {
            w.keepTogether(80)
            let cd = data.calc.cycleDay(for: e.start).map { "  ·  Cycle day \($0)" } ?? ""
            w.text("\(stamp(e.start))  ·  \(e.durationText)  ·  \(e.sideText)\(cd)", font: .systemFont(ofSize: 11, weight: .semibold))
            if !e.regionsText.isEmpty { w.text("Areas (\(e.areas.count)): \(e.regionsText)", indent: 12) }
            if let a = e.areas.first {
                w.text("Feels: " + [e.feelingsText.isEmpty ? "No sensation chosen" : e.feelingsText,
                                    "\(e.maxIntensity)/10", a.pattern.label].joined(separator: " · "), indent: 12)
            }
            if let s = e.areas.first(where: \.startedHere) { w.text("Started in: \(s.region.label)", indent: 12) }
            if e.trigger != .unknown { w.text("Trigger: \(e.trigger.label)", indent: 12) }
            if !e.otherText.isEmpty { w.text("Other symptoms: \(e.otherText)", indent: 12) }
            let during = data.readings.filter { $0.duringEpisode && $0.date >= e.start.addingTimeInterval(-600) && $0.date <= e.start.addingTimeInterval(3 * 3600) }
            for r in during { w.text("BP during episode: \(r.bpText)" + (r.heartRate.map { ", HR \($0)" } ?? ""), indent: 12) }
            if !e.notes.isEmpty { w.text("Notes: \(e.notes)", indent: 12, color: .darkGray) }
            w.space(6)
        }
        w.space(10)
    }

    private static func bloodPressure(_ data: ReportData, _ w: PDFWriter) {
        let rs = data.readings.sorted { $0.date > $1.date }
        w.heading("Blood pressure")
        guard !rs.isEmpty else {
            w.text("None in this range.", color: .gray)
            w.space(12)
            return
        }
        let avgS = rs.map(\.systolic).reduce(0, +) / rs.count
        let avgD = rs.map(\.diastolic).reduce(0, +) / rs.count
        w.bullet("\(rs.count) readings. Average \(avgS)/\(avgD). Systolic range \(rs.map(\.systolic).min()!) to \(rs.map(\.systolic).max()!).")
        w.space(4)
        let cols: [CGFloat] = [150, 250, 320]
        w.row(["Time", "Position", "BP", "HR / note"], tabs: cols, bold: true)
        for r in rs {
            var extra = r.heartRate.map { "\($0) bpm" } ?? ""
            if r.duringEpisode { extra += (extra.isEmpty ? "" : ", ") + "during numbness" }
            if !r.note.isEmpty { extra += (extra.isEmpty ? "" : ", ") + r.note }
            w.row([stamp(r.date), r.position.label, r.bpText, extra], tabs: cols)
        }
        w.space(14)
    }

    private static func cycle(_ data: ReportData, _ w: PDFWriter) {
        let ds = data.cycleDays.filter { !$0.isEmpty }.sorted { $0.day > $1.day }
        w.heading("Menstrual cycle")
        guard !ds.isEmpty else {
            w.text("None in this range.", color: .gray)
            return
        }
        let cal = Calendar.current
        let starts = data.periodStarts
        if !starts.isEmpty {
            let lengths = Dictionary(uniqueKeysWithValues: zip(data.calc.starts, data.calc.lengths))
            w.bullet("Period starts: " + starts.map { s in
                day(s) + (lengths[s].map { " (\($0)-day cycle)" } ?? "")
            }.joined(separator: "; "))
        }
        if let avg = data.calc.averageLength { w.bullet("Average cycle length: \(avg) days") }

        // Days with flow per period, and the heaviest flow.
        let flowDays = ds.filter { $0.flow != .noFlow }
        if !flowDays.isEmpty {
            let heaviest = flowDays.map(\.flow).max { Flow.allCases.firstIndex(of: $0)! < Flow.allCases.firstIndex(of: $1)! }!
            w.bullet("\(flowDays.count) days with flow. Heaviest: \(heaviest.label).")
        }

        // Symptoms in the 7 days before each period start.
        var pre: [CycleDay] = []
        for s in starts {
            let from = cal.date(byAdding: .day, value: -7, to: s)!
            pre += data.cycleDays.filter { $0.day >= from && $0.day < s }
        }
        if !pre.isEmpty {
            let labels = pre.flatMap { Array($0.symptoms).map(\.label) + Array($0.moods).map(\.label) }
            if let top = topCounts(labels, limit: 6) { w.bullet("Most common in the 7 days before a period: \(top)") }
            let pains = pre.map(\.pain).filter { $0 > 0 }
            if !pains.isEmpty { w.bullet("Pain in those days: average \(pains.reduce(0, +) / pains.count)/10, highest \(pains.max()!)/10") }
        }
        w.space(8)

        for d in ds {
            w.keepTogether(50)
            let cd = data.calc.cycleDay(for: d.day).map { "  ·  Cycle day \($0)" } ?? ""
            w.text(d.day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) + cd,
                   font: .systemFont(ofSize: 11, weight: .semibold))
            if d.flow != .noFlow { w.text("Flow: \(d.flow.label)" + (d.products.map { ", \($0) pads/tampons" } ?? ""), indent: 12) }
            if d.pain > 0 { w.text("Pain / cramps: \(d.pain)/10", indent: 12) }
            if !d.symptomsText.isEmpty { w.text("Symptoms: \(d.symptomsText)", indent: 12) }
            if !d.moodsText.isEmpty { w.text("Mood: \(d.moodsText)", indent: 12) }
            if !d.notes.isEmpty { w.text("Notes: \(d.notes)", indent: 12, color: .darkGray) }
            w.space(4)
        }
    }

    // MARK: CSV

    static func csvFiles(_ data: ReportData) throws -> [URL] {
        let dir = FileManager.default.temporaryDirectory
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        let dayF = DateFormatter()
        dayF.dateFormat = "yyyy-MM-dd"
        var urls: [URL] = []

        if data.includeNumbness {
            var rows = [["episode_start", "duration_min", "ongoing", "cycle_day", "trigger", "other_symptoms",
                         "area", "side", "sensations", "strength", "pattern", "started_here", "notes"]]
            for e in data.episodes.sorted(by: { $0.start < $1.start }) {
                let base = [f.string(from: e.start), e.durationMinutes.map { String($0) } ?? "", e.ongoing ? "yes" : "no",
                            data.calc.cycleDay(for: e.start).map(String.init) ?? "", e.trigger.label, e.otherText]
                for a in e.areas {
                    rows.append(base + [a.region.label, a.region.side.rawValue, a.feelingsText, String(a.intensity),
                                        a.pattern.label, a.startedHere ? "yes" : "no", e.notes])
                }
            }
            urls.append(try write(rows, to: dir.appendingPathComponent("Numbness episodes.csv")))
        }
        if data.includeBP {
            var rows = [["date_time", "systolic", "diastolic", "heart_rate", "position", "during_numbness", "note"]]
            for r in data.readings.sorted(by: { $0.date < $1.date }) {
                rows.append([f.string(from: r.date), String(r.systolic), String(r.diastolic), r.heartRate.map(String.init) ?? "",
                             r.position.label, r.duringEpisode ? "yes" : "no", r.note])
            }
            urls.append(try write(rows, to: dir.appendingPathComponent("Blood pressure.csv")))
        }
        if data.includeCycle {
            var rows = [["date", "cycle_day", "flow", "pads_tampons", "pain", "symptoms", "mood", "notes"]]
            for d in data.cycleDays.filter({ !$0.isEmpty }).sorted(by: { $0.day < $1.day }) {
                rows.append([dayF.string(from: d.day), data.calc.cycleDay(for: d.day).map(String.init) ?? "", d.flow.label,
                             d.products.map(String.init) ?? "", String(d.pain), d.symptomsText, d.moodsText, d.notes])
            }
            urls.append(try write(rows, to: dir.appendingPathComponent("Cycle diary.csv")))
        }
        return urls
    }

    // MARK: Helpers

    private static func write(_ rows: [[String]], to url: URL) throws -> URL {
        let text = rows.map { $0.map(escape).joined(separator: ",") }.joined(separator: "\r\n")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func escape(_ s: String) -> String {
        guard s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func stamp(_ d: Date) -> String {
        d.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }

    private static func day(_ d: Date) -> String {
        d.formatted(date: .abbreviated, time: .omitted)
    }

    private static func topCounts(_ labels: [String], limit: Int) -> String? {
        guard !labels.isEmpty else { return nil }
        let counts = Dictionary(labels.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(limit)
            .map { "\($0.key) (\($0.value))" }
            .joined(separator: ", ")
    }
}

/// Minimal flowing-text PDF writer with page breaks.
final class PDFWriter {
    private let page = CGRect(x: 0, y: 0, width: 612, height: 792)
    private let margin: CGFloat = 48
    private var y: CGFloat = 0
    private var pageNumber = 0
    private var ctx: UIGraphicsPDFRendererContext?

    private var contentWidth: CGFloat { page.width - margin * 2 }
    private var bottom: CGFloat { page.height - margin }

    func render(_ body: (PDFWriter) -> Void) -> Data {
        UIGraphicsPDFRenderer(bounds: page).pdfData { ctx in
            self.ctx = ctx
            newPage()
            body(self)
            footer()
        }
    }

    private func newPage() {
        if pageNumber > 0 { footer() }
        ctx?.beginPage()
        pageNumber += 1
        y = margin
    }

    private func footer() {
        let s = NSAttributedString(string: "Page \(pageNumber)", attributes: [
            .font: UIFont.systemFont(ofSize: 9), .foregroundColor: UIColor.gray,
        ])
        s.draw(at: CGPoint(x: page.width - margin - s.size().width, y: page.height - margin + 16))
    }

    func keepTogether(_ height: CGFloat) {
        if y + height > bottom { newPage() }
    }

    func space(_ h: CGFloat) { y += h }

    func heading(_ s: String) {
        keepTogether(60)
        text(s, font: .systemFont(ofSize: 15, weight: .bold))
        let line = UIBezierPath()
        line.move(to: CGPoint(x: margin, y: y))
        line.addLine(to: CGPoint(x: page.width - margin, y: y))
        UIColor.lightGray.setStroke()
        line.lineWidth = 0.5
        line.stroke()
        y += 6
    }

    func bullet(_ s: String) { text("•  " + s, indent: 4) }

    func text(_ s: String, font: UIFont = .systemFont(ofSize: 11), indent: CGFloat = 0, color: UIColor = .black) {
        draw(NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]), indent: indent)
    }

    func image(_ img: UIImage, width: CGFloat) {
        let h = width * img.size.height / img.size.width
        keepTogether(h + 8)
        img.draw(in: CGRect(x: margin, y: y, width: width, height: h))
        y += h + 8
    }

    func row(_ cells: [String], tabs: [CGFloat], bold: Bool = false) {
        let style = NSMutableParagraphStyle()
        style.tabStops = tabs.map { NSTextTab(textAlignment: .left, location: $0) }
        style.lineBreakMode = .byTruncatingTail
        draw(NSAttributedString(string: cells.joined(separator: "\t"), attributes: [
            .font: UIFont.systemFont(ofSize: 10, weight: bold ? .semibold : .regular),
            .foregroundColor: UIColor.black,
            .paragraphStyle: style,
        ]), indent: 0)
    }

    private func draw(_ attr: NSAttributedString, indent: CGFloat) {
        let width = contentWidth - indent
        let rect = attr.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                     options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        let h = ceil(rect.height)
        if y + h > bottom { newPage() }
        attr.draw(with: CGRect(x: margin + indent, y: y, width: width, height: h),
                  options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        y += h + 3
    }
}
