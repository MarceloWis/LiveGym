import SwiftUI
import SwiftData
import LiveGymCore

@main
struct LiveGymApp: App {
    let modelContainer: ModelContainer

    init() {
        let schema = Schema(LiveGymSchema.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            self.modelContainer = container
            try? SeedCatalog.seedIfNeeded(in: container.mainContext)
            WatchSyncService.shared.ativar(com: container)
        } catch {
            fatalError("Falha ao inicializar ModelContainer no iOS: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                ProgressDashboardView()
                    .tabItem {
                        Label("Evolução", systemImage: "chart.line.uptrend.xyaxis")
                    }

                PlansListView()
                    .tabItem {
                        Label("Planos", systemImage: "list.bullet.clipboard")
                    }
            }
        }
        .modelContainer(modelContainer)
    }
}
