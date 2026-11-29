import Foundation

/// Finds period start days and cycle days from the diary.
/// A period starts on a day with light or heavier flow when the 2 days before it have no period flow.
struct CycleCalc {
    let starts: [Date]
    private let cal = Calendar.current

    init(days: [CycleDay]) {
        let cal = Calendar.current
        let flowDays = Set(days.filter { $0.flow.isPeriod }.map { cal.startOfDay(for: $0.day) })
        starts = flowDays.sorted().filter { d in
            let p1 = cal.date(byAdding: .day, value: -1, to: d)!
            let p2 = cal.date(byAdding: .day, value: -2, to: d)!
            return !flowDays.contains(p1) && !flowDays.contains(p2)
        }
    }

    func lastStart(onOrBefore date: Date) -> Date? {
        let d = cal.startOfDay(for: date)
        return starts.last { $0 <= d }
    }

    func cycleDay(for date: Date) -> Int? {
        guard let s = lastStart(onOrBefore: date) else { return nil }
        let n = cal.dateComponents([.day], from: s, to: cal.startOfDay(for: date)).day ?? 0
        return n + 1
    }

    /// Lengths in days between consecutive period starts, oldest first.
    var lengths: [Int] {
        zip(starts, starts.dropFirst()).map { cal.dateComponents([.day], from: $0, to: $1).day ?? 0 }
    }

    /// Average of the cycle lengths between 15 and 60 days.
    var averageLength: Int? {
        let valid = lengths.filter { (15...60).contains($0) }
        guard !valid.isEmpty else { return nil }
        return Int((Double(valid.reduce(0, +)) / Double(valid.count)).rounded())
    }

    var validCycleCount: Int { lengths.filter { (15...60).contains($0) }.count }
}
