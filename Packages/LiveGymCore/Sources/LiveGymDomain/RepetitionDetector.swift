import Foundation

/// Amostra de movimento agnóstica de plataforma (alimentada por CMDeviceMotion a ~50 Hz no watchOS).
public struct MotionSample: Sendable, Equatable {
    public let timestamp: TimeInterval
    public let userAccelerationX: Double
    public let userAccelerationY: Double
    public let userAccelerationZ: Double
    public let rotationRateX: Double
    public let rotationRateY: Double
    public let rotationRateZ: Double

    public init(
        timestamp: TimeInterval,
        userAccelerationX: Double,
        userAccelerationY: Double,
        userAccelerationZ: Double,
        rotationRateX: Double = 0,
        rotationRateY: Double = 0,
        rotationRateZ: Double = 0
    ) {
        self.timestamp = timestamp
        self.userAccelerationX = userAccelerationX
        self.userAccelerationY = userAccelerationY
        self.userAccelerationZ = userAccelerationZ
        self.rotationRateX = rotationRateX
        self.rotationRateY = rotationRateY
        self.rotationRateZ = rotationRateZ
    }

    public var accelerationMagnitude: Double {
        (userAccelerationX * userAccelerationX
         + userAccelerationY * userAccelerationY
         + userAccelerationZ * userAccelerationZ).squareRoot()
    }

    public var rotationMagnitude: Double {
        (rotationRateX * rotationRateX
         + rotationRateY * rotationRateY
         + rotationRateZ * rotationRateZ).squareRoot()
    }

    /// Combina aceleração linear (G) e velocidade angular (rad/s) para captar tanto empurrar/puxar quanto rotações do antebraço.
    public var combinedMotionSignal: Double {
        accelerationMagnitude + (rotationMagnitude * 0.25)
    }
}

public struct RepetitionDetectorConfig: Sendable, Equatable {
    /// Limiar mínimo de aceleração filtrada (em G) para iniciar uma fase de movimento.
    public let limiarInicioG: Double
    /// Limiar de retorno próximo ao repouso (histerese) para concluir o ciclo.
    public let limiarRetornoG: Double
    /// Tempo mínimo (segundos) entre duas repetições válidas para evitar duplicação.
    public let cooldownMinimoSegundos: TimeInterval
    /// Fator do filtro passa-baixa exponencial (0 < alpha <= 1).
    public let alphaFiltro: Double

    public init(
        limiarInicioG: Double = 0.16,
        limiarRetornoG: Double = 0.07,
        cooldownMinimoSegundos: TimeInterval = 0.65,
        alphaFiltro: Double = 0.35
    ) {
        self.limiarInicioG = limiarInicioG
        self.limiarRetornoG = limiarRetornoG
        self.cooldownMinimoSegundos = cooldownMinimoSegundos
        self.alphaFiltro = alphaFiltro
    }
}

/// Contrato plugável para detecção de repetições (Fase 1 determinística, Fase 2 CoreML).
public protocol RepetitionDetector: Sendable {
    var contagemAtual: Int { get }
    mutating func processar(_ amostra: MotionSample) -> Bool
    mutating func resetar()
}

/// Detector determinístico baseado em filtro passa-baixa + máquina de estados com histerese e cooldown.
public struct DeterministicRepetitionDetector: RepetitionDetector {
    private enum Fase: Sendable {
        case ocioso
        case emMovimento
    }

    public let config: RepetitionDetectorConfig
    public private(set) var contagemAtual: Int = 0

    private var fase: Fase = .ocioso
    private var magnitudeFiltrada: Double = 0
    private var ultimoTimestampContado: TimeInterval?

    public init(config: RepetitionDetectorConfig = RepetitionDetectorConfig()) {
        self.config = config
    }

    /// Processa uma amostra de 50 Hz e retorna `true` exatamente quando uma repetição é concluída.
    public mutating func processar(_ amostra: MotionSample) -> Bool {
        let mag = amostra.combinedMotionSignal
        magnitudeFiltrada = config.alphaFiltro * mag + (1.0 - config.alphaFiltro) * magnitudeFiltrada

        switch fase {
        case .ocioso:
            if magnitudeFiltrada >= config.limiarInicioG {
                fase = .emMovimento
            }
            return false

        case .emMovimento:
            if magnitudeFiltrada <= config.limiarRetornoG {
                fase = .ocioso
                if let ultimo = ultimoTimestampContado,
                   (amostra.timestamp - ultimo) < config.cooldownMinimoSegundos {
                    return false
                }
                ultimoTimestampContado = amostra.timestamp
                contagemAtual += 1
                return true
            }
            return false
        }
    }

    public mutating func resetar() {
        contagemAtual = 0
        fase = .ocioso
        magnitudeFiltrada = 0
        ultimoTimestampContado = nil
    }
}
