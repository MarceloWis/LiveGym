import SwiftUI
import SwiftData
import LiveGymCore

@main
struct LiveGymWatchApp: App {
    let modelContainer: ModelContainer
    @State private var workoutManager = WorkoutSessionManager()

    init() {
        let schema = Schema(LiveGymSchema.models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: schema, configurations: [config])
            self.modelContainer = container
            try? SeedCatalog.seedIfNeeded(in: container.mainContext)
            WatchSyncService.shared.ativar(com: container)
        } catch {
            fatalError("Falha ao inicializar ModelContainer no watchOS: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            WatchHomeView()
                .environment(workoutManager)
                .task {
                    await workoutManager.solicitarAutorizacaoHealthKit()
                    await workoutManager.recuperarSessaoSeExistir()
                }
        }
        .modelContainer(modelContainer)
    }
}
