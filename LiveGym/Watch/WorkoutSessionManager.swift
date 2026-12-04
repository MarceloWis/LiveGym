import Foundation
import HealthKit
import Observation
#if os(watchOS)
import WatchKit
#endif
import LiveGymCore

/// Motor de Sessão ativa no watchOS:
/// - Conduz `HKWorkoutSession` (`.traditionalStrengthTraining`) + `HKLiveWorkoutBuilder`
/// - Suporta `recoverActiveWorkoutSession` para sobreviver a reinícios
/// - Grava o UUID da `Sessão` em `HKMetadataKeyExternalUUID`
/// - Gerencia o timer de descanso automático compatível com Always-On Display e hápticos
@MainActor
@Observable
final class WorkoutSessionManager: NSObject {
    var emAndamento: Bool = false
    var frequenciaCardiaca: Double = 0
    var caloriasAtivas: Double = 0
    var iniciadaEm: Date?

    // Timer de descanso
    var descansoAtivo: Bool = false
    var descansoTerminaEm: Date?
    var descansoTotalSegundos: Int = 90

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var restTask: Task<Void, Never>?

    var onDescansoConcluido: (() -> Void)?

    func solicitarAutorizacaoHealthKit() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let tiposEscrita: Set<HKSampleType> = [HKObjectType.workoutType()]
        let tiposLeitura: Set<HKObjectType> = [
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKObjectType.workoutType()
        ]
        try? await healthStore.requestAuthorization(toShare: tiposEscrita, read: tiposLeitura)
    }

    func iniciarSessaoHealthKit() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            emAndamento = true
            iniciadaEm = Date()
            return
        }

        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor

        do {
            let novaSessao = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            let novoBuilder = novaSessao.associatedWorkoutBuilder()
            novoBuilder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: config)

            novaSessao.delegate = self
            novoBuilder.delegate = self

            let agora = Date()
            self.session = novaSessao
            self.builder = novoBuilder
            self.iniciadaEm = agora
            self.emAndamento = true

            novaSessao.startActivity(with: agora)
            try await novoBuilder.beginCollection(at: agora)
            tocarHaptico(.start)
        } catch {
            // Fallback offline/simulador: permite continuar o treino mesmo sem HealthKit
            emAndamento = true
            iniciadaEm = Date()
        }
    }

    func recuperarSessaoSeExistir() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        if let recuperada = try? await healthStore.recoverActiveWorkoutSession() {
            self.session = recuperada
            self.builder = recuperada.associatedWorkoutBuilder()
            self.session?.delegate = self
            self.builder?.delegate = self
            self.emAndamento = true
        }
    }

    func finalizarSessaoHealthKit(sessaoID: UUID) async {
        cancelarDescanso()
        defer {
            emAndamento = false
            session = nil
            builder = nil
            iniciadaEm = nil
        }

        guard let session, let builder else { return }
        let fim = Date()
        session.end()
        do {
            try await builder.endCollection(at: fim)
            try await builder.addMetadata([
                HKMetadataKeyExternalUUID: sessaoID.uuidString
            ])
            _ = try await builder.finishWorkout()
            tocarHaptico(.stop)
        } catch {
            // Sessão já fica salva no SwiftData como fonte de verdade
        }
    }

    // MARK: - Descanso Automático + Hápticos

    func iniciarDescanso(segundos: Int) {
        cancelarDescanso()
        guard segundos > 0 else { return }
        descansoTotalSegundos = segundos
        descansoTerminaEm = Date().addingTimeInterval(TimeInterval(segundos))
        descansoAtivo = true
        agendarAlertaDeFimDoDescanso()
    }

    func adicionarTempoDescanso(_ segundos: Int) {
        guard let fimAtual = descansoTerminaEm else { return }
        descansoTerminaEm = fimAtual.addingTimeInterval(TimeInterval(segundos))
        descansoTotalSegundos += segundos
        agendarAlertaDeFimDoDescanso()
    }

    func pularDescanso() {
        cancelarDescanso()
        onDescansoConcluido?()
    }

    func cancelarDescanso() {
        restTask?.cancel()
        restTask = nil
        descansoAtivo = false
        descansoTerminaEm = nil
    }

    private func agendarAlertaDeFimDoDescanso() {
        restTask?.cancel()
        guard let fim = descansoTerminaEm else { return }
        restTask = Task { [weak self] in
            let restante = fim.timeIntervalSinceNow
            if restante > 0 {
                try? await Task.sleep(for: .seconds(restante))
            }
            guard !Task.isCancelled, let self else { return }
            self.descansoAtivo = false
            self.descansoTerminaEm = nil
            self.tocarHaptico(.notification)
            self.onDescansoConcluido?()
        }
    }

    enum HapticoTipo {
        case start, stop, success, notification, click
    }

    func tocarHaptico(_ tipo: HapticoTipo) {
        #if os(watchOS)
        let device = WKInterfaceDevice.current()
        switch tipo {
        case .start: device.play(.start)
        case .stop: device.play(.stop)
        case .success: device.play(.success)
        case .notification: device.play(.notification)
        case .click: device.play(.click)
        }
        #endif
    }
}

extension WorkoutSessionManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {}

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: any Error) {}
}

extension WorkoutSessionManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType,
                  let statistics = workoutBuilder.statistics(for: quantityType) else { continue }
            Task { @MainActor in
                switch quantityType {
                case HKQuantityType(.heartRate):
                    let bpm = statistics.mostRecentQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())) ?? 0
                    self.frequenciaCardiaca = bpm
                case HKQuantityType(.activeEnergyBurned):
                    let kcal = statistics.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                    self.caloriasAtivas = kcal
                default:
                    break
                }
            }
        }
    }
}
