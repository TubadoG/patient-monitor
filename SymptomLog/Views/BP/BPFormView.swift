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
    @FocusState private var focus: Field?

    private enum Field: Hashable { case sys, dia, hr }

    /// True when a reading has all its digits: 3 digits, or 2 digits that start with 3 to 9.
    private static func isComplete(_ s: String) -> Bool {
        let d = s.filter(\.isNumber)
        if d.count >= 3 { return true }
        if d.count == 2, let f = d.first, ("3"..."9").contains(f) { return true }
        return false
    }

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
                    NumberField(title: "Systolic (top)", text: $sysText, unit: "mmHg", field: Field.sys, focus: $focus)
                    NumberField(title: "Diastolic (bottom)", text: $diaText, unit: "mmHg", field: Field.dia, focus: $focus)
                    NumberField(title: "Heart rate", text: $hrText, unit: "bpm", field: Field.hr, focus: $focus)
                } footer: {
                    Text("The cursor moves to the next box when a number is complete.")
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
            .onChange(of: sysText) { _, v in if focus == .sys && Self.isComplete(v) { focus = .dia } }
            .onChange(of: diaText) { _, v in if focus == .dia && Self.isComplete(v) { focus = .hr } }
            .onChange(of: hrText) { _, v in if focus == .hr && v.filter(\.isNumber).count >= 3 { focus = nil } }
            .task {
                guard reading == nil else { return }
                try? await Task.sleep(for: .milliseconds(450))
                focus = .sys
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    if focus == .sys || focus == .dia {
                        Button("Next") { focus = focus == .sys ? .dia : .hr }
                    }
                    Button("Done") { focus = nil }.bold()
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
