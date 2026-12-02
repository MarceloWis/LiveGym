import Foundation
import SwiftData
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

@MainActor
public final class WatchSyncService: NSObject {
    public static let shared = WatchSyncService()

    private let contextKey = "livegym_watch_context_v1"
    private let sessaoKey = "livegym_sessao_snapshot_v1"
    private var modelContainer: ModelContainer?

    private override init() {
        super.init()
    }

    public func ativar(com container: ModelContainer) {
        self.modelContainer = container
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        #endif
    }

    /// iPhone -> Watch: envia Plano ativo e catálogo de Exercícios via updateApplicationContext.
    public func enviarContextoParaWatch(_ payload: WatchContextPayload) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? WCSession.default.updateApplicationContext([contextKey: data])
        #endif
    }

    /// Watch -> iPhone: envia Sessão concluída via transferUserInfo (garantia offline).
    public func enviarSessaoParaIPhone(_ sessao: SessaoSnapshot) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(sessao) else { return }
        WCSession.default.transferUserInfo([sessaoKey: data])
        #endif
    }
}

#if canImport(WatchConnectivity)
extension WatchSyncService: WCSessionDelegate {
    nonisolated public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {}

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext[contextKey] as? Data,
              let payload = try? JSONDecoder().decode(WatchContextPayload.self, from: data) else { return }
        Task { @MainActor in
            guard let container = self.modelContainer else { return }
            try? SyncMerger.aplicarContexto(payload, em: container.mainContext)
        }
    }

    nonisolated public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo[sessaoKey] as? Data,
              let snapshot = try? JSONDecoder().decode(SessaoSnapshot.self, from: data) else { return }
        Task { @MainActor in
            guard let container = self.modelContainer else { return }
            try? SyncMerger.importarSessao(snapshot, em: container.mainContext)
        }
    }
}
#endif
