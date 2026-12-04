import Foundation
import CoreMotion
import Observation
import LiveGymCore

/// Serviço de sensores CoreMotion (50 Hz) para Detecção de Repetições em tempo real no watchOS.
/// Fica ativo apenas durante uma Série em execução e desliga automaticamente em pausas/descanso.
@MainActor
@Observable
final class MotionRepetitionService {
    var ativo: Bool = false
    var repeticoesDetectadas: Int = 0

    // Telemetria de debug ao vivo
    var sensorDisponivel: Bool = false
    var amostrasRecebidas: Int = 0
    var ultimoAccel: Double = 0
    var ultimoGyro: Double = 0
    var ultimoSinal: Double = 0
    var ultimoErro: String?

    private let motionManager = CMMotionManager()
    private let queue: OperationQueue = {
        let q = OperationQueue()
        q.name = "com.marcelowis.LiveGym.motion"
        q.maxConcurrentOperationCount = 1
        return q
    }()

    private var detector: any RepetitionDetector
    var onRepeticaoDetectada: ((Int) -> Void)?

    init(detector: any RepetitionDetector = DeterministicRepetitionDetector()) {
        self.detector = detector
    }

    func iniciar(resetarContagem: Bool = true) {
        if resetarContagem {
            detector.resetar()
            repeticoesDetectadas = 0
            amostrasRecebidas = 0
        }
        sensorDisponivel = motionManager.isDeviceMotionAvailable
        guard sensorDisponivel else {
            ativo = false
            ultimoErro = "isDeviceMotionAvailable = false"
            return
        }
        guard !ativo else { return }

        ultimoErro = nil
        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0 // 50 Hz
        ativo = true

        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, error in
            if let error {
                Task { @MainActor [weak self] in
                    self?.ultimoErro = error.localizedDescription
                }
                return
            }
            guard let motion else { return }
            let amostra = MotionSample(
                timestamp: motion.timestamp,
                userAccelerationX: motion.userAcceleration.x,
                userAccelerationY: motion.userAcceleration.y,
                userAccelerationZ: motion.userAcceleration.z,
                rotationRateX: motion.rotationRate.x,
                rotationRateY: motion.rotationRate.y,
                rotationRateZ: motion.rotationRate.z
            )
            Task { @MainActor [weak self] in
                guard let self, self.ativo else { return }
                self.amostrasRecebidas += 1
                self.ultimoAccel = amostra.accelerationMagnitude
                self.ultimoGyro = amostra.rotationMagnitude
                self.ultimoSinal = amostra.combinedMotionSignal
                if self.detector.processar(amostra) {
                    self.repeticoesDetectadas = self.detector.contagemAtual
                    self.onRepeticaoDetectada?(self.repeticoesDetectadas)
                }
            }
        }
    }

    func pausar() {
        guard ativo else { return }
        motionManager.stopDeviceMotionUpdates()
        ativo = false
    }

    func pararEResetar() {
        pausar()
        detector.resetar()
        repeticoesDetectadas = 0
    }
}
