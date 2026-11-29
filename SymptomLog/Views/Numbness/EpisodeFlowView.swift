import SwiftUI
import SwiftData

@Observable
final class EpisodeDraft {
    var regions: [RegionID] = []
    var details: [String: AreaDetail] = [:]
    var start = Date.now
    var ongoing = false
    var durationText = ""
    var trigger: Trigger = .unknown
    var other: Set<OtherSymptom> = []
    var notes = ""

    init(episode: Episode?) {
        guard let e = episode else { return }
        let areas = e.areas
        regions = areas.map(\.region)
        details = Dictionary(uniqueKeysWithValues: areas.map { ($0.region.id, $0) })
        start = e.start
        ongoing = e.ongoing
        if let m = e.durationMinutes { durationText = m == m.rounded() ? String(Int(m)) : String(m) }
        trigger = e.trigger
        other = e.other
        notes = e.notes
    }

    func detail(for r: RegionID) -> AreaDetail { details[r.id] ?? AreaDetail(region: r) }

    func binding(for r: RegionID) -> Binding<AreaDetail> {
        Binding(get: { self.detail(for: r) }, set: { self.details[r.id] = $0 })
    }

    var areas: [AreaDetail] { regions.map(detail(for:)) }

    var duration: Double? {
        Double(durationText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }
}

/// 3 steps: mark the body map, describe each area, then add the details.
struct EpisodeFlowView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let episode: Episode?
    @State private var draft: EpisodeDraft
    @State private var path: [Step] = []

    enum Step: Hashable { case questions, details }

    init(episode: Episode?) {
        self.episode = episode
        _draft = State(initialValue: EpisodeDraft(episode: episode))
    }

    var body: some View {
        NavigationStack(path: $path) {
            BodyStep(draft: draft, onNext: { path.append(.questions) })
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
                .navigationDestination(for: Step.self) { step in
                    switch step {
                    case .questions:
                        QuestionStep(draft: draft, onNext: { path.append(.details) })
                    case .details:
                        DetailStep(draft: draft, isEditing: episode != nil, onSave: save, onDelete: delete)
                    }
                }
        }
    }

    private func save() {
        let e = episode ?? Episode()
        e.areas = draft.areas
        e.start = draft.start
        e.ongoing = draft.ongoing
        e.durationMinutes = draft.ongoing ? nil : draft.duration
        e.trigger = draft.trigger
        e.other = draft.other
        e.notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if episode == nil { context.insert(e) }
        dismiss()
    }

    private func delete() {
        if let episode { context.delete(episode) }
        dismiss()
    }
}

// MARK: - Step 1: body map

private struct BodyStep: View {
    @Bindable var draft: EpisodeDraft
    let onNext: () -> Void
    @State private var view: BodyView = .front

    var body: some View {
        VStack(spacing: 12) {
            Picker("View", selection: $view) {
                ForEach(BodyView.allCases) { v in
                    let n = draft.regions.filter { $0.view == v }.count
                    Text(n > 0 ? "\(v.label) (\(n))" : v.label).tag(v)
                }
            }
            .pickerStyle(.segmented)

            Text("Tap or drag over each place you feel it.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            BodyMapPicker(view: view, selected: $draft.regions)
                .frame(maxHeight: .infinity)

            if !draft.regions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(draft.regions) { r in
                            Button {
                                draft.regions.removeAll { $0 == r }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(r.label)
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                }
                                .font(.footnote)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(r.label)")
                        }
                    }
                }
            }

            Button(action: onNext) {
                Text(draft.regions.isEmpty ? "Mark at least 1 area" : "Next: describe \(draft.regions.count) area\(draft.regions.count == 1 ? "" : "s")")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .disabled(draft.regions.isEmpty)
        }
        .padding()
        .navigationTitle("Where do you feel it?")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Step 2: questions for each area

private struct QuestionStep: View {
    @Bindable var draft: EpisodeDraft
    let onNext: () -> Void

    var body: some View {
        Form {
            ForEach(Array(draft.regions.enumerated()), id: \.element) { index, r in
                let area = draft.binding(for: r)
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("What does it feel like?").font(.subheadline.weight(.medium))
                        ChipGrid(selection: area.feelings)
                    }
                    VStack(alignment: .leading) {
                        Text("Strength: \(area.wrappedValue.intensity) of 10").font(.subheadline.weight(.medium))
                        Slider(value: Binding(get: { Double(area.wrappedValue.intensity) },
                                              set: { area.wrappedValue.intensity = Int($0) }),
                               in: 1...10, step: 1) {
                            Text("Strength")
                        } minimumValueLabel: { Text("1") } maximumValueLabel: { Text("10") }
                    }
                    Picker("Pattern", selection: area.pattern) {
                        ForEach(SpreadPattern.allCases) { Text($0.label).tag($0) }
                    }
                    if draft.regions.count > 1 {
                        Toggle("It started here first", isOn: area.startedHere)
                    }
                } header: {
                    Text("\(index + 1) of \(draft.regions.count): \(r.label)")
                        .font(.headline)
                        .textCase(nil)
                }
            }
        }
        .navigationTitle("Describe each area")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Next", action: onNext).bold() }
        }
    }
}

// MARK: - Step 3: time, trigger, other symptoms

private struct DetailStep: View {
    @Bindable var draft: EpisodeDraft
    let isEditing: Bool
    let onSave: () -> Void
    let onDelete: () -> Void
    @State private var confirmDelete = false

    private let quick: [(String, String)] = [("30 sec", "0.5"), ("1 min", "1"), ("2 min", "2"), ("5 min", "5"), ("15 min", "15"), ("1 hr", "60")]

    var body: some View {
        Form {
            Section("When") {
                DatePicker("Started", selection: $draft.start)
                Toggle("Still happening", isOn: $draft.ongoing)
                if !draft.ongoing {
                    HStack {
                        Text("Duration")
                        Spacer()
                        TextField("minutes", text: $draft.durationText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                        Text("min").foregroundStyle(.secondary)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quick, id: \.1) { label, value in
                                Button(label) { draft.durationText = value }
                                    .buttonStyle(.bordered)
                                    .tint(draft.durationText == value ? .accentColor : .secondary)
                                    .font(.subheadline)
                            }
                        }
                    }
                }
            }

            Section("What happened just before") {
                Picker("Trigger", selection: $draft.trigger) {
                    ForEach(Trigger.allCases) { Text($0.label).tag($0) }
                }
            }

            Section {
                ChipGrid(selection: $draft.other)
            } header: {
                Text("Other symptoms at the same time")
            }

            Section("Notes") {
                TextField("What you were doing, how it ended", text: $draft.notes, axis: .vertical)
                    .lineLimit(3...8)
            }

            if isEditing {
                Section {
                    Button("Delete episode", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Save", action: onSave).bold() }
        }
        .confirmationDialog("Delete this episode?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
        }
    }
}
