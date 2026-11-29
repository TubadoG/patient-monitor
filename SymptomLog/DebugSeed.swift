#if DEBUG
import Foundation
import SwiftData
import CoreData

/// Debug builds only. Launch arguments:
///   -seedDemo YES    fills an empty store with sample data
///   -tab N           opens tab N (0 to 3)
///   -openEpisode YES opens the new-episode flow
///   -openBP YES      opens the new BP reading form
///   -initCloudKitSchema YES  sends the record types to the CloudKit Development environment
enum DebugSeed {
    static var tab: Int { UserDefaults.standard.integer(forKey: "tab") }
    static var openEpisode: Bool { UserDefaults.standard.bool(forKey: "openEpisode") }
    static var openBP: Bool { UserDefaults.standard.bool(forKey: "openBP") }

    /// Creates the CloudKit Development schema from the SwiftData models.
    /// Uses a temporary store, so the app's own data is not touched.
    static func initializeCloudKitSchemaIfRequested() {
        guard UserDefaults.standard.bool(forKey: "initCloudKitSchema") else { return }
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: [Episode.self, BPReading.self, CycleDay.self]) else {
            print("[SchemaInit] Could not make the managed object model")
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("schema-init.sqlite")
        let desc = NSPersistentStoreDescription(url: url)
        desc.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: "iCloud.io.bcconsulting.symptomlog")
        desc.shouldAddStoreAsynchronously = false
        let container = NSPersistentCloudKitContainer(name: "SchemaInit", managedObjectModel: model)
        container.persistentStoreDescriptions = [desc]
        var loadError: Error?
        container.loadPersistentStores { _, err in loadError = err }
        if let loadError {
            print("[SchemaInit] Load failed: \(loadError)")
            return
        }
        do {
            try container.initializeCloudKitSchema()
            print("[SchemaInit] Success")
        } catch {
            print("[SchemaInit] Failed: \(error)")
        }
        if let store = container.persistentStoreCoordinator.persistentStores.first {
            try? container.persistentStoreCoordinator.remove(store)
        }
        try? FileManager.default.removeItem(at: url)
    }

    @MainActor
    static func runIfRequested(_ container: ModelContainer) {
        guard UserDefaults.standard.bool(forKey: "seedDemo") else { return }
        let ctx = container.mainContext
        guard (try? ctx.fetchCount(FetchDescriptor<Episode>())) == 0 else { return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        func day(_ offset: Int, _ hour: Int = 9) -> Date {
            cal.date(byAdding: .hour, value: hour, to: cal.date(byAdding: .day, value: offset, to: today)!)!
        }

        let samples: [(Int, [RegionID], Trigger)] = [
            (-1, [RegionID(view: .front, slot: .hand, side: .left), RegionID(view: .front, slot: .forearm, side: .left)], .standingUp),
            (-4, [RegionID(view: .front, slot: .head, side: .left), RegionID(view: .front, slot: .upperArm, side: .left)], .atRest),
            (-9, [RegionID(view: .back, slot: .thigh, side: .left), RegionID(view: .back, slot: .lowerLeg, side: .left)], .sittingLong),
            (-15, [RegionID(view: .front, slot: .hand, side: .left)], .onWaking),
        ]
        for (offset, regions, trigger) in samples {
            let e = Episode()
            e.start = day(offset, 15)
            e.durationMinutes = 5
            e.trigger = trigger
            e.areas = regions.enumerated().map { i, r in
                AreaDetail(region: r, feelings: i == 0 ? [.numbness, .tingling] : [.tingling], intensity: 6 - i,
                           pattern: .comesAndGoes, startedHere: i == 0)
            }
            ctx.insert(e)
        }

        for i in 0..<10 {
            let r = BPReading()
            r.date = day(-i, 8)
            r.systolic = 118 + (i * 7) % 25
            r.diastolic = 76 + (i * 3) % 12
            r.heartRate = 68 + i
            ctx.insert(r)
        }

        let flows: [Flow] = [.medium, .heavy, .heavy, .medium, .light, .spotting]
        for start in [-33, -5] {
            for (i, f) in flows.enumerated() {
                let d = CycleDay()
                d.day = cal.startOfDay(for: day(start + i))
                d.flow = f
                d.products = f.isPeriod ? 3 + i % 3 : nil
                d.pain = i < 2 ? 6 - i : 0
                d.symptoms = i < 2 ? [.cramps, .lowerBackPain] : []
                ctx.insert(d)
            }
            for i in 1...3 {
                let d = CycleDay()
                d.day = cal.startOfDay(for: day(start - i))
                d.pain = 3
                d.symptoms = [.bloating, .breastTenderness]
                d.moods = [.irritable]
                ctx.insert(d)
            }
        }
        try? ctx.save()
    }
}
#endif
