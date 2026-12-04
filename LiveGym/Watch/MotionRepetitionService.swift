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
        }
        guard motionManager.isDeviceMotionAvailable else {
            ativo = false
            return
        }
        guard !ativo else { return }

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0 // 50 Hz
        ativo = true

        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, _ in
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
