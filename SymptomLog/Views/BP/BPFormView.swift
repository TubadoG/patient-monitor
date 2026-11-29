import SwiftUI
import SwiftData

struct BPFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let reading: BPReading?

    @State private var date: Date
    @State private var sysText: String
    @State private var diaText: String
    @State private var hrText: String
    @State private var position: BPPosition
    @State private var duringEpisode: Bool
    @State private var note: String
    @State private var confirmDelete = false

    init(reading: BPReading?) {
        self.reading = reading
        _date = State(initialValue: reading?.date ?? .now)
        _sysText = State(initialValue: reading.map { String($0.systolic) } ?? "")
        _diaText = State(initialValue: reading.map { String($0.diastolic) } ?? "")
        _hrText = State(initialValue: reading?.heartRate.map(String.init) ?? "")
        _position = State(initialValue: reading?.position ?? .sitting)
        _duringEpisode = State(initialValue: reading?.duringEpisode ?? false)
        _note = State(initialValue: reading?.note ?? "")
    }

    private var isValid: Bool {
        guard let s = sysText.intValue, let d = diaText.intValue else { return false }
        return (50...300).contains(s) && (30...200).contains(d) && s > d
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NumberField(title: "Systolic (top)", text: $sysText, unit: "mmHg")
                    NumberField(title: "Diastolic (bottom)", text: $diaText, unit: "mmHg")
                    NumberField(title: "Heart rate", text: $hrText, unit: "bpm")
                }
                Section {
                    DatePicker("Time", selection: $date)
                    Picker("Position", selection: $position) {
                        ForEach(BPPosition.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("During a numbness episode", isOn: $duringEpisode)
                }
                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical)
                }
                if reading != nil {
                    Section {
                        Button("Delete reading", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(reading == nil ? "Blood pressure" : "Edit reading")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).bold().disabled(!isValid) }
            }
            .confirmationDialog("Delete this reading?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let reading { context.delete(reading) }
                    dismiss()
                }
            }
        }
    }

    private func save() {
        guard let s = sysText.intValue, let d = diaText.intValue else { return }
        let r = reading ?? BPReading()
        r.date = date
        r.systolic = s
        r.diastolic = d
        r.heartRate = hrText.intValue
        r.position = position
        r.duringEpisode = duringEpisode
        r.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if reading == nil { context.insert(r) }
        dismiss()
    }
}
