import SwiftUI
import SwiftData

struct NumbnessView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Episode.start, order: .reverse) private var episodes: [Episode]
    @Query(sort: \CycleDay.day) private var cycleDays: [CycleDay]

    private struct Editing: Identifiable {
        let episode: Episode?
        var id: String { episode?.id.uuidString ?? "new" }
    }

    @State private var editing: Editing?

    private var recent: [Episode] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: .now)!
        return episodes.filter { $0.start >= cutoff }
    }

    private var days: [(day: Date, items: [Episode])] {
        let grouped = Dictionary(grouping: episodes) { Calendar.current.startOfDay(for: $0.start) }
        return grouped.keys.sorted(by: >).map { ($0, grouped[$0]!) }
    }

    var body: some View {
        let calc = CycleCalc(days: cycleDays)
        NavigationStack {
            List {
                Section {
                    ActionButton(title: "Log numbness", subtitle: "Mark where on the body map",
                                 systemImage: "hand.point.up.left.fill", tint: .red) { editing = Editing(episode: nil) }
                }

                if !recent.isEmpty {
                    Section("Where it happened, last 30 days") {
                        BodyHeatMap(counts: BodyHeatMap.counts(for: recent), showSideLabels: false)
                            .frame(height: 230)
                            .padding(.vertical, 6)
                    }
                }

                if episodes.isEmpty {
                    ContentUnavailableView("No episodes yet", systemImage: "figure.stand",
                                           description: Text("Tap Log numbness when an episode starts."))
                        .listRowBackground(Color.clear)
                }

                ForEach(days, id: \.day) { day in
                    Section(day.day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().year())) {
                        ForEach(day.items) { e in
                            Button { editing = Editing(episode: e) } label: {
                                EpisodeRow(episode: e, cycleDay: calc.cycleDay(for: e.start))
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Delete", role: .destructive) { context.delete(e) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Numbness")
            .sheet(item: $editing) { EpisodeFlowView(episode: $0.episode) }
            #if DEBUG
            .onAppear { if DebugSeed.openEpisode && editing == nil { editing = Editing(episode: nil) } }
            #endif
        }
    }
}

struct EpisodeRow: View {
    let episode: Episode
    let cycleDay: Int?

    var body: some View {
        let areas = episode.areas
        let marked = Set(areas.map(\.region))
        let view: BodyView = marked.contains { $0.view == .front } || marked.isEmpty ? .front : .back
        HStack(alignment: .top, spacing: 12) {
            BodyMapCanvas(view: view, fill: { marked.contains($0) ? .red.opacity(0.85) : Color(.systemGray5) },
                          showSideLabels: false)
                .frame(width: 34, height: 74)
            VStack(alignment: .leading, spacing: 3) {
                Text(episode.regionsText.isEmpty ? "No areas marked" : episode.regionsText)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                if !episode.feelingsText.isEmpty {
                    Text(episode.feelingsText).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Text([episode.start.formatted(date: .omitted, time: .shortened),
                      episode.durationText,
                      "Strength \(episode.maxIntensity)/10",
                      cycleDay.map { "Cycle day \($0)" }].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if episode.trigger != .unknown {
                    Text("Trigger: \(episode.trigger.label)").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}
