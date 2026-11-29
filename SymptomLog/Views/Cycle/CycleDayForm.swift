import SwiftUI
import SwiftData

struct CycleDayForm: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let existing: CycleDay?
    let cycleDay: Int?

    @State private var flow: Flow
    @State private var products: Int
    @State private var pain: Double
    @State private var symptoms: Set<CycleSymptom>
    @State private var moods: Set<Mood>
    @State private var notes: String
    @State private var confirmDelete = false

    init(date: Date, existing: CycleDay?, cycleDay: Int?) {
        self.date = date
        self.existing = existing
        self.cycleDay = cycleDay
        _flow = State(initialValue: existing?.flow ?? .noFlow)
        _products = State(initialValue: existing?.products ?? 0)
        _pain = State(initialValue: Double(existing?.pain ?? 0))
        _symptoms = State(initialValue: existing?.symptoms ?? [])
        _moods = State(initialValue: existing?.moods ?? [])
        _notes = State(initialValue: existing?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if let cycleDay {
                    Section { LabeledContent("Cycle day", value: "\(cycleDay)") }
                }

                Section("Period flow") {
                    SingleChoiceChips(selection: $flow)
                    if flow != .noFlow {
                        Stepper("Pads / tampons used: \(products)", value: $products, in: 0...40)
                    }
                }

                Section("Pain / cramps: \(pain == 0 ? "none" : "\(Int(pain)) of 10")") {
                    Slider(value: $pain, in: 0...10, step: 1) {
                        Text("Pain")
                    } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("10") }
                }

                Section("Symptoms") {
                    ChipGrid(selection: $symptoms)
                }

                Section("Mood") {
                    ChipGrid(selection: $moods)
                }

                Section("Notes") {
                    TextField("Optional", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                }

                if existing != nil {
                    Section {
                        Button("Delete this day", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).bold() }
            }
            .confirmationDialog("Delete this day?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let existing { context.delete(existing) }
                    dismiss()
                }
            }
        }
    }

    private func save() {
        let d = existing ?? CycleDay()
        d.day = Calendar.current.startOfDay(for: date)
        d.flow = flow
        d.products = flow == .noFlow || products == 0 ? nil : products
        d.pain = Int(pain)
        d.symptoms = symptoms
        d.moods = moods
        d.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if existing == nil {
            if !d.isEmpty { context.insert(d) }
        } else if d.isEmpty {
            context.delete(d)
        }
        dismiss()
    }
}
