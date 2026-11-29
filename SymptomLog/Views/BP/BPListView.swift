import SwiftUI
import SwiftData

struct BPListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BPReading.date, order: .reverse) private var readings: [BPReading]

    private struct Editing: Identifiable {
        let reading: BPReading?
        var id: String { reading?.id.uuidString ?? "new" }
    }

    @State private var editing: Editing?

    private var days: [(day: Date, items: [BPReading])] {
        let grouped = Dictionary(grouping: readings) { Calendar.current.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0]!) }
    }

    private var week: [BPReading] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
        return readings.filter { $0.date >= cutoff }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ActionButton(title: "Add reading", subtitle: "Blood pressure and heart rate",
                                 systemImage: "heart.text.square", tint: .pink) { editing = Editing(reading: nil) }
                }

                if let last = readings.first {
                    Section("Summary") {
                        LabeledContent("Last reading", value: "\(last.bpText) · \(last.date.formatted(.relative(presentation: .named)))")
                        if !week.isEmpty {
                            let sys = week.map(\.systolic).reduce(0, +) / week.count
                            let dia = week.map(\.diastolic).reduce(0, +) / week.count
                            LabeledContent("7-day average", value: "\(sys)/\(dia) (\(week.count) readings)")
                        }
                    }
                }

                if readings.isEmpty {
                    ContentUnavailableView("No readings yet", systemImage: "heart.text.square",
                                           description: Text("Tap Add reading after you measure."))
                        .listRowBackground(Color.clear)
                }

                ForEach(days, id: \.day) { day in
                    Section(day.day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())) {
                        ForEach(day.items) { r in
                            Button { editing = Editing(reading: r) } label: { BPRow(reading: r) }
                                .buttonStyle(.plain)
                                .swipeActions {
                                    Button("Delete", role: .destructive) { context.delete(r) }
                                }
                        }
                    }
                }
            }
            .navigationTitle("Blood pressure")
            .sheet(item: $editing) { BPFormView(reading: $0.reading) }
            #if DEBUG
            .onAppear { if DebugSeed.openBP && editing == nil { editing = Editing(reading: nil) } }
            #endif
        }
    }
}

private struct BPRow: View {
    let reading: BPReading

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(reading.bpText) mmHg" + (reading.heartRate.map { " · \($0) bpm" } ?? ""))
                    .font(.body.weight(.medium).monospacedDigit())
                Text([reading.date.formatted(date: .omitted, time: .shortened),
                      reading.position.label,
                      reading.duringEpisode ? "During numbness" : nil].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !reading.note.isEmpty {
                    Text(reading.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if reading.systolic >= 140 || reading.diastolic >= 90 {
                Image(systemName: "arrow.up.circle.fill").foregroundStyle(.orange).accessibilityLabel("High")
            } else if reading.systolic < 90 || reading.diastolic < 60 {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(.blue).accessibilityLabel("Low")
            }
        }
        .contentShape(Rectangle())
    }
}
