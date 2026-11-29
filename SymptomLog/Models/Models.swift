import Foundation
import SwiftData

// CloudKit sync requires every stored property to have a default value
// and forbids unique constraints, so the models follow those rules.

/// The answers for one marked body area.
struct AreaDetail: Codable, Hashable, Identifiable {
    var region: RegionID
    var feelings: Set<Feeling> = [.numbness]
    var intensity: Int = 5
    var pattern: SpreadPattern = .steady
    var startedHere: Bool = false

    var id: String { region.id }

    var feelingsText: String {
        Feeling.allCases.filter(feelings.contains).map(\.label).joined(separator: ", ")
    }
}

@Model
final class Episode {
    var id: UUID = UUID()
    var start: Date = Date()
    var durationMinutes: Double?
    var ongoing: Bool = false
    /// JSON-encoded [AreaDetail].
    var areasData: Data?
    var otherRaw: [String] = []
    var triggerRaw: String = Trigger.unknown.rawValue
    var notes: String = ""

    init() {}

    var areas: [AreaDetail] {
        get {
            guard let areasData, let v = try? JSONDecoder().decode([AreaDetail].self, from: areasData) else { return [] }
            return v
        }
        set { areasData = try? JSONEncoder().encode(newValue) }
    }

    var other: Set<OtherSymptom> {
        get { Set(otherRaw.compactMap(OtherSymptom.init(rawValue:))) }
        set { otherRaw = OtherSymptom.allCases.filter(newValue.contains).map(\.rawValue) }
    }

    var trigger: Trigger {
        get { Trigger(rawValue: triggerRaw) ?? .unknown }
        set { triggerRaw = newValue.rawValue }
    }

    var maxIntensity: Int { areas.map(\.intensity).max() ?? 0 }

    var regionsText: String { areas.map(\.region.label).joined(separator: ", ") }

    var feelingsText: String {
        let all = areas.reduce(into: Set<Feeling>()) { $0.formUnion($1.feelings) }
        return Feeling.allCases.filter(all.contains).map(\.label).joined(separator: ", ")
    }

    var otherText: String {
        OtherSymptom.allCases.filter(other.contains).map(\.label).joined(separator: ", ")
    }

    var sideText: String {
        let sides = Set(areas.map(\.region.side))
        switch (sides.contains(.left), sides.contains(.right)) {
        case (true, false): return "Left side"
        case (false, true): return "Right side"
        case (true, true): return "Both sides"
        default: return "Middle"
        }
    }

    var durationText: String {
        if ongoing { return "Ongoing" }
        guard let m = durationMinutes else { return "Duration not set" }
        if m < 1 { return "\(Int((m * 60).rounded())) sec" }
        if m == m.rounded() { return "\(Int(m)) min" }
        return String(format: "%.1f min", m)
    }
}

@Model
final class BPReading {
    var id: UUID = UUID()
    var date: Date = Date()
    var systolic: Int = 0
    var diastolic: Int = 0
    var heartRate: Int?
    var positionRaw: String = BPPosition.sitting.rawValue
    var duringEpisode: Bool = false
    var note: String = ""

    init() {}

    var position: BPPosition {
        get { BPPosition(rawValue: positionRaw) ?? .sitting }
        set { positionRaw = newValue.rawValue }
    }

    var bpText: String { "\(systolic)/\(diastolic)" }
}

/// One cycle diary entry per calendar day.
@Model
final class CycleDay {
    var id: UUID = UUID()
    /// Start of the calendar day.
    var day: Date = Date()
    var flowRaw: String = Flow.noFlow.rawValue
    /// Pads or tampons used that day.
    var products: Int?
    var pain: Int = 0
    var symptomsRaw: [String] = []
    var moodsRaw: [String] = []
    var notes: String = ""

    init() {}

    var flow: Flow {
        get { Flow(rawValue: flowRaw) ?? .noFlow }
        set { flowRaw = newValue.rawValue }
    }

    var symptoms: Set<CycleSymptom> {
        get { Set(symptomsRaw.compactMap(CycleSymptom.init(rawValue:))) }
        set { symptomsRaw = CycleSymptom.allCases.filter(newValue.contains).map(\.rawValue) }
    }

    var moods: Set<Mood> {
        get { Set(moodsRaw.compactMap(Mood.init(rawValue:))) }
        set { moodsRaw = Mood.allCases.filter(newValue.contains).map(\.rawValue) }
    }

    var hasSymptoms: Bool { pain > 0 || !symptomsRaw.isEmpty || !moodsRaw.isEmpty }
    var isEmpty: Bool { flow == .noFlow && !hasSymptoms && notes.isEmpty }

    var symptomsText: String { CycleSymptom.allCases.filter(symptoms.contains).map(\.label).joined(separator: ", ") }
    var moodsText: String { Mood.allCases.filter(moods.contains).map(\.label).joined(separator: ", ") }

    var summary: String {
        var parts: [String] = []
        if flow != .noFlow { parts.append("\(flow.label) flow" + (products.map { " (\($0) used)" } ?? "")) }
        if pain > 0 { parts.append("Pain \(pain)/10") }
        if !symptomsText.isEmpty { parts.append(symptomsText) }
        if !moodsText.isEmpty { parts.append(moodsText) }
        return parts.isEmpty ? (notes.isEmpty ? "No entries" : notes) : parts.joined(separator: " · ")
    }
}
