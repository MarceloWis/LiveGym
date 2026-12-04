import Foundation
import Testing
@testable import LiveGymDomain

@Suite("Detector Determinístico de Repetições")
struct RepetitionDetectorTests {
    @Test("Conta ciclos completos acima do limiar respeitando cooldown")
    func contaCiclosValidos() {
        var detector = DeterministicRepetitionDetector(
            config: RepetitionDetectorConfig(
                limiarInicioG: 0.30,
                limiarRetornoG: 0.12,
                cooldownMinimoSegundos: 0.75,
                alphaFiltro: 0.5
            )
        )

        var detectadas = 0
        // 3 ciclos espaçados de 1.5s
        for ciclo in 0..<3 {
            let base = Double(ciclo) * 1.5
            // Pico de movimento
            for i in 0..<4 {
                if detector.processar(MotionSample(timestamp: base + Double(i) * 0.05, userAccelerationX: 0, userAccelerationY: 0.6, userAccelerationZ: 0)) {
                    detectadas += 1
                }
            }
            // Retorno ao repouso
            for i in 0..<6 {
                if detector.processar(MotionSample(timestamp: base + 0.3 + Double(i) * 0.05, userAccelerationX: 0, userAccelerationY: 0.02, userAccelerationZ: 0)) {
                    detectadas += 1
                }
            }
        }

        #expect(detectadas == 3)
        #expect(detector.contagemAtual == 3)
    }

    @Test("Ignora ruído de baixa amplitude durante pausas")
    func ignoraRuidoEmPausa() {
        var detector = DeterministicRepetitionDetector()
        for i in 0..<50 {
            let contou = detector.processar(
                MotionSample(timestamp: Double(i) * 0.02, userAccelerationX: 0.05, userAccelerationY: 0.06, userAccelerationZ: 0.04)
            )
            #expect(!contou)
        }
        #expect(detector.contagemAtual == 0)
    }

    @Test("Cooldown impede contagem dupla muito rápida")
    func cooldownBloqueiaDuplicacao() {
        var detector = DeterministicRepetitionDetector(
            config: RepetitionDetectorConfig(
                limiarInicioG: 0.25,
                limiarRetornoG: 0.10,
                cooldownMinimoSegundos: 1.0,
                alphaFiltro: 1.0
            )
        )

        _ = detector.processar(MotionSample(timestamp: 0.0, userAccelerationX: 0, userAccelerationY: 0.5, userAccelerationZ: 0))
        let primeira = detector.processar(MotionSample(timestamp: 0.2, userAccelerationX: 0, userAccelerationY: 0.0, userAccelerationZ: 0))
        #expect(primeira == true)

        // Segundo pico 0.3s depois (menor que cooldown de 1.0s)
        _ = detector.processar(MotionSample(timestamp: 0.4, userAccelerationX: 0, userAccelerationY: 0.5, userAccelerationZ: 0))
        let segunda = detector.processar(MotionSample(timestamp: 0.5, userAccelerationX: 0, userAccelerationY: 0.0, userAccelerationZ: 0))
        #expect(segunda == false)
        #expect(detector.contagemAtual == 1)
    }
}
