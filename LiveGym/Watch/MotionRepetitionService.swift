import Foundation
import CoreMotion
import Observation
import LiveGymCore

/// Serviço de sensores CoreMotion (50 Hz) para Detecção de Repetições em tempo real no watchOS.
/// Usa `OperationQueue.main` com `.xArbitraryZVertical` e fallback para acelerômetro puro.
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

        let temDeviceMotion = motionManager.isDeviceMotionAvailable
        let temAccel = motionManager.isAccelerometerAvailable
        sensorDisponivel = temDeviceMotion || temAccel

        guard sensorDisponivel else {
            ativo = false
            ultimoErro = "Sensores indisponíveis (simulador?)"
            return
        }
        guard !ativo else { return }

        ultimoErro = nil
        ativo = true

        if temDeviceMotion {
            motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
            motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, error in
                guard let self, self.ativo else { return }
                if let error {
                    self.ultimoErro = error.localizedDescription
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
                self.processarAmostra(amostra)
            }
        } else {
            motionManager.accelerometerUpdateInterval = 1.0 / 50.0
            motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, error in
                guard let self, self.ativo else { return }
                if let error {
                    self.ultimoErro = error.localizedDescription
                    return
                }
                guard let data else { return }
                // Remove ~1G da gravidade aproximada na magnitude
                let magBruta = (data.acceleration.x * data.acceleration.x
                                + data.acceleration.y * data.acceleration.y
                                + data.acceleration.z * data.acceleration.z).squareRoot()
                let deltaG = abs(magBruta - 1.0)
                let amostra = MotionSample(
                    timestamp: data.timestamp,
                    userAccelerationX: deltaG,
                    userAccelerationY: 0,
                    userAccelerationZ: 0
                )
                self.processarAmostra(amostra)
            }
        }
    }

    private func processarAmostra(_ amostra: MotionSample) {
        amostrasRecebidas += 1
        ultimoAccel = amostra.accelerationMagnitude
        ultimoGyro = amostra.rotationMagnitude
        ultimoSinal = amostra.combinedMotionSignal
        if detector.processar(amostra) {
            repeticoesDetectadas = detector.contagemAtual
            onRepeticaoDetectada?(repeticoesDetectadas)
        }
    }

    func pausar() {
        guard ativo else { return }
        motionManager.stopDeviceMotionUpdates()
        motionManager.stopAccelerometerUpdates()
        ativo = false
    }

    func pararEResetar() {
        pausar()
        detector.resetar()
        repeticoesDetectadas = 0
    }
}
