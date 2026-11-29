import Foundation

protocol Labeled {
    var label: String { get }
}

// MARK: - Numbness

/// The type of sensation in one marked body area.
enum Feeling: String, CaseIterable, Identifiable, Codable, Labeled {
    case numbness, tingling, burning, cold, heaviness, weakness
    case aching, sharpPain, shooting, buzzing, tightness, splitFeeling
    var id: String { rawValue }
    var label: String {
        switch self {
        case .numbness: "Numb"
        case .tingling: "Tingling / pins and needles"
        case .burning: "Burning"
        case .cold: "Cold"
        case .heaviness: "Heavy"
        case .weakness: "Weak"
        case .aching: "Aching"
        case .sharpPain: "Sharp pain"
        case .shooting: "Shooting / electric"
        case .buzzing: "Buzzing / vibration"
        case .tightness: "Tight / squeezing"
        case .splitFeeling: "Split feeling"
        }
    }
}

enum SpreadPattern: String, CaseIterable, Identifiable, Codable, Labeled {
    case steady, comesAndGoes, spreading, unsure
    var id: String { rawValue }
    var label: String {
        switch self {
        case .steady: "Steady"
        case .comesAndGoes: "Comes and goes"
        case .spreading: "Spreading"
        case .unsure: "Unsure"
        }
    }
}

/// Symptoms that are not tied to one body area.
enum OtherSymptom: String, CaseIterable, Identifiable, Labeled {
    case dizziness, lightheaded, balance, headache, severeHeadache
    case visionChange, speechTrouble, facialDroop, confusion
    case palpitations, chestPain, shortnessOfBreath, nausea, fatigue, anxiety
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dizziness: "Dizzy / spinning"
        case .lightheaded: "Lightheaded / faint"
        case .balance: "Balance loss"
        case .headache: "Headache"
        case .severeHeadache: "Sudden severe headache"
        case .visionChange: "Vision change"
        case .speechTrouble: "Speech trouble"
        case .facialDroop: "Face droop"
        case .confusion: "Confusion"
        case .palpitations: "Racing heart"
        case .chestPain: "Chest pain"
        case .shortnessOfBreath: "Short of breath"
        case .nausea: "Nausea"
        case .fatigue: "Fatigue"
        case .anxiety: "Anxiety / panic"
        }
    }
}

enum Trigger: String, CaseIterable, Identifiable, Labeled {
    case unknown, standingUp, sittingUp, lyingDown, sittingLong, lyingOnSide, turningHead
    case walking, exertion, atRest, onWaking, afterMeal, stress, heat
    var id: String { rawValue }
    var label: String {
        switch self {
        case .unknown: "Unknown"
        case .standingUp: "Standing up"
        case .sittingUp: "Sitting up"
        case .lyingDown: "Lying down"
        case .sittingLong: "Sitting a long time"
        case .lyingOnSide: "Lying on that side"
        case .turningHead: "Turning head / neck"
        case .walking: "Walking"
        case .exertion: "Exertion"
        case .atRest: "At rest"
        case .onWaking: "On waking"
        case .afterMeal: "After a meal"
        case .stress: "Stress"
        case .heat: "Heat / hot shower"
        }
    }
}

// MARK: - Blood pressure

enum BPPosition: String, CaseIterable, Identifiable, Labeled {
    case sitting, lying, standing
    var id: String { rawValue }
    var label: String {
        switch self {
        case .sitting: "Sitting"
        case .lying: "Lying down"
        case .standing: "Standing"
        }
    }
}

// MARK: - Cycle

enum Flow: String, CaseIterable, Identifiable, Labeled {
    case noFlow, spotting, light, medium, heavy, veryHeavy
    var id: String { rawValue }
    var label: String {
        switch self {
        case .noFlow: "None"
        case .spotting: "Spotting"
        case .light: "Light"
        case .medium: "Medium"
        case .heavy: "Heavy"
        case .veryHeavy: "Very heavy"
        }
    }
    /// Spotting does not count as a period day.
    var isPeriod: Bool { self != .noFlow && self != .spotting }
}

enum CycleSymptom: String, CaseIterable, Identifiable, Labeled {
    case cramps, lowerBackPain, breastTenderness, bloating, clots, headache, migraine
    case fatigue, acne, cravings, nausea, bowelChanges, poorSleep, hotFlashes, jointAches, dizziness
    var id: String { rawValue }
    var label: String {
        switch self {
        case .cramps: "Cramps"
        case .lowerBackPain: "Lower back pain"
        case .breastTenderness: "Breast tenderness"
        case .bloating: "Bloating"
        case .clots: "Clots"
        case .headache: "Headache"
        case .migraine: "Migraine"
        case .fatigue: "Fatigue"
        case .acne: "Acne"
        case .cravings: "Cravings"
        case .nausea: "Nausea"
        case .bowelChanges: "Bowel changes"
        case .poorSleep: "Poor sleep"
        case .hotFlashes: "Hot flashes / sweats"
        case .jointAches: "Joint aches"
        case .dizziness: "Dizziness"
        }
    }
}

enum Mood: String, CaseIterable, Identifiable, Labeled {
    case calm, irritable, anxious, low, moodSwings, teary, brainFog
    var id: String { rawValue }
    var label: String {
        switch self {
        case .calm: "Calm"
        case .irritable: "Irritable"
        case .anxious: "Anxious"
        case .low: "Low / sad"
        case .moodSwings: "Mood swings"
        case .teary: "Teary"
        case .brainFog: "Brain fog"
        }
    }
}
