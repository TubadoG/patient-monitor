import SwiftUI
import SwiftData

@main
struct SymptomLogApp: App {
    let container: ModelContainer

    init() {
        #if DEBUG
        DebugSeed.initializeCloudKitSchemaIfRequested()
        #endif
        let schema = Schema([Episode.self, BPReading.self, CycleDay.self])
        do {
            // .automatic syncs to the private iCloud database when the iCloud entitlement is present.
            let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            container = try! ModelContainer(for: schema, configurations: local)
        }
        #if DEBUG
        DebugSeed.runIfRequested(container)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}

struct RootView: View {
    #if DEBUG
    @State private var tab = DebugSeed.tab
    #else
    @State private var tab = 0
    #endif

    var body: some View {
        TabView(selection: $tab) {
            Tab("Numbness", systemImage: "hand.point.up.left.fill", value: 0) { NumbnessView() }
            Tab("Blood pressure", systemImage: "heart.text.square", value: 1) { BPListView() }
            Tab("Cycle", systemImage: "drop", value: 2) { CycleView() }
            Tab("Report", systemImage: "doc.richtext", value: 3) { ReportView() }
        }
    }
}
