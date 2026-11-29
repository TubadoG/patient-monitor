import SwiftUI
import SwiftData

struct CycleView: View {
    @Query(sort: \CycleDay.day) private var days: [CycleDay]
    @Query(sort: \Episode.start) private var episodes: [Episode]

    private struct DayRef: Identifiable {
        let date: Date
        var id: Date { date }
    }

    @State private var month = Calendar.current.startOfMonth(for: .now)
    @State private var editing: DayRef?

    private var byDay: [Date: CycleDay] {
        Dictionary(days.map { (Calendar.current.startOfDay(for: $0.day), $0) }, uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        let calc = CycleCalc(days: days)
        let entries = byDay
        let episodeDays = Set(episodes.map { Calendar.current.startOfDay(for: $0.start) })
        let starts = Set(calc.starts)

        NavigationStack {
            List {
                Section {
                    if let cd = calc.cycleDay(for: .now), let last = calc.lastStart(onOrBefore: .now) {
                        LabeledContent("Cycle day", value: "\(cd)")
                        LabeledContent("Last period started", value: last.formatted(.dateTime.month(.abbreviated).day()))
                        if let avg = calc.averageLength {
                            LabeledContent("Average cycle", value: "\(avg) days (\(calc.validCycleCount) cycle\(calc.validCycleCount == 1 ? "" : "s"))")
                        }
                    } else {
                        Text("Log the days of your period to see your cycle day and cycle length.")
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    MonthCalendar(month: $month) { date in
                        let e = entries[date]
                        return MonthCalendar.DayInfo(
                            flow: e?.flow ?? .noFlow,
                            hasSymptoms: e?.hasSymptoms ?? false,
                            hasEpisode: episodeDays.contains(date),
                            isPeriodStart: starts.contains(date)
                        )
                    } onTap: { editing = DayRef(date: $0) }
                } footer: {
                    HStack(spacing: 14) {
                        legend(Color.red.opacity(0.65), "Period")
                        legend(.purple, "Symptoms")
                        legend(.orange, "Numbness")
                    }
                    .padding(.top, 4)
                }

                let recent = days.filter { !$0.isEmpty }.sorted { $0.day > $1.day }.prefix(14)
                if !recent.isEmpty {
                    Section("Recent entries") {
                        ForEach(Array(recent)) { d in
                            Button { editing = DayRef(date: Calendar.current.startOfDay(for: d.day)) } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(d.day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
                                         + (calc.cycleDay(for: d.day).map { " · Cycle day \($0)" } ?? ""))
                                        .font(.body.weight(.medium))
                                    Text(d.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Cycle")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Log today") { editing = DayRef(date: Calendar.current.startOfDay(for: .now)) }
                }
            }
            .sheet(item: $editing) { ref in
                CycleDayForm(date: ref.date, existing: entries[ref.date], cycleDay: calc.cycleDay(for: ref.date))
            }
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text)
        }
    }
}

struct MonthCalendar: View {
    struct DayInfo {
        var flow: Flow = .noFlow
        var hasSymptoms = false
        var hasEpisode = false
        var isPeriodStart = false
    }

    @Binding var month: Date
    let info: (Date) -> DayInfo
    let onTap: (Date) -> Void

    private let cal = Calendar.current

    private var cells: [Date?] {
        let range = cal.range(of: .day, in: .month, for: month)!
        let lead = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
        return Array(repeating: nil, count: lead) + range.map { cal.date(byAdding: .day, value: $0 - 1, to: month)! }
    }

    private var weekdaySymbols: [String] {
        let s = cal.veryShortWeekdaySymbols
        let i = cal.firstWeekday - 1
        return Array(s[i...] + s[..<i])
    }

    var body: some View {
        let today = cal.startOfDay(for: .now)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        VStack(spacing: 10) {
            HStack {
                Button { month = cal.date(byAdding: .month, value: -1, to: month)! } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Previous month")
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year())).font(.headline)
                Spacer()
                Button { month = cal.date(byAdding: .month, value: 1, to: month)! } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .disabled(month >= cal.startOfMonth(for: .now))
                .accessibilityLabel("Next month")
            }
            .buttonStyle(.borderless)

            HStack(spacing: 2) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, s in
                    Text(s).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        dayCell(date, info: info(date), isToday: date == today, isFuture: date > today)
                    } else {
                        Color.clear.frame(height: 46)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func dayCell(_ date: Date, info: DayInfo, isToday: Bool, isFuture: Bool) -> some View {
        let dark = info.flow == .medium || info.flow == .heavy || info.flow == .veryHeavy
        return Button { onTap(date) } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: date))")
                    .font(.subheadline.weight(isToday || info.isPeriodStart ? .bold : .regular))
                    .foregroundStyle(dark ? Color.white : Color.primary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(info.flow.color))
                    .overlay(Circle().stroke(isToday ? Color.accentColor : .clear, lineWidth: 2))
                HStack(spacing: 3) {
                    Circle().fill(.purple).frame(width: 5, height: 5).opacity(info.hasSymptoms ? 1 : 0)
                    Circle().fill(.orange).frame(width: 5, height: 5).opacity(info.hasEpisode ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .opacity(isFuture ? 0.35 : 1)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted)
                            + (info.flow != .noFlow ? ", \(info.flow.label) flow" : "")
                            + (info.hasSymptoms ? ", symptoms" : "")
                            + (info.hasEpisode ? ", numbness episode" : ""))
    }
}
