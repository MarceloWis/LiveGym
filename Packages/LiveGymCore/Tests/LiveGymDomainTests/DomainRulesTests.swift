import Foundation
import Testing
@testable import LiveGymDomain

@Suite("Regras de Domínio do LiveGym")
struct DomainRulesTests {
    let supinoID = UUID()
    let rotinaA = UUID()
    let rotinaB = UUID()
    let rotinaC = UUID()

    @Test("Recorde Pessoal ignora séries de Aquecimento e prioriza maior carga ou mais reps")
    func recordePessoalIgnoraAquecimento() {
        let s1 = SessaoSnapshot(
            iniciadaEm: Date(timeIntervalSince1970: 1000),
            encerradaEm: Date(timeIntervalSince1970: 4000),
            series: [
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 100, repeticoes: 20, tipo: .aquecimento),
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 8, tipo: .valida),
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 10, tipo: .valida)
            ]
        )

        let pr = DomainRules.calcularRecordePessoal(exercicioID: supinoID, em: [s1])
        #expect(pr?.cargaKg == 40)
        #expect(pr?.repeticoes == 10)
    }

    @Test("Tendência detecta Recorde Pessoal por carga e por repetições")
    func tendenciaDetectaPR() {
        let anterior = SessaoSnapshot(
            iniciadaEm: Date(timeIntervalSince1970: 1000),
            encerradaEm: Date(timeIntervalSince1970: 4000),
            series: [
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 10, tipo: .valida)
            ]
        )
        let atualMaisCarga = SessaoSnapshot(
            iniciadaEm: Date(timeIntervalSince1970: 8000),
            encerradaEm: Date(timeIntervalSince1970: 11000),
            series: [
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 42, repeticoes: 10, tipo: .valida)
            ]
        )
        let atualMaisReps = SessaoSnapshot(
            iniciadaEm: Date(timeIntervalSince1970: 8000),
            encerradaEm: Date(timeIntervalSince1970: 11000),
            series: [
                SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 12, tipo: .valida)
            ]
        )

        #expect(DomainRules.compararTendencia(exercicioID: supinoID, sessaoAtual: atualMaisCarga, historicoAnterior: [anterior]) == .recordePessoal(deltaTexto: "+2 kg"))
        #expect(DomainRules.compararTendencia(exercicioID: supinoID, sessaoAtual: atualMaisReps, historicoAnterior: [anterior]) == .recordePessoal(deltaTexto: "+2 reps"))
    }

    @Test("Rotação automática sugere a próxima Rotina e volta para a primeira ao fim do ciclo")
    func rotacaoAutomaticaDeRotina() {
        let rotinas = [rotinaA, rotinaB, rotinaC]
        #expect(DomainRules.proximaRotinaID(rotinasOrdenadasIDs: rotinas, sessoes: []) == rotinaA)

        let sessaoA = SessaoSnapshot(rotinaID: rotinaA, iniciadaEm: Date(timeIntervalSince1970: 1000))
        #expect(DomainRules.proximaRotinaID(rotinasOrdenadasIDs: rotinas, sessoes: [sessaoA]) == rotinaB)

        let sessaoC = SessaoSnapshot(rotinaID: rotinaC, iniciadaEm: Date(timeIntervalSince1970: 2000))
        #expect(DomainRules.proximaRotinaID(rotinasOrdenadasIDs: rotinas, sessoes: [sessaoA, sessaoC]) == rotinaA)
    }

    @Test("Deduplicação por UUID preserva versão mais completa da Sessão")
    func deduplicacaoPorUUID() {
        let id = UUID()
        let parcial = SessaoSnapshot(id: id, series: [
            SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 10)
        ])
        let completa = SessaoSnapshot(id: id, series: [
            SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 10),
            SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 10)
        ])

        let resultado = DomainRules.deduplicarSessoesPorUUID([parcial, completa])
        #expect(resultado.count == 1)
        #expect(resultado.first?.series.count == 2)
    }

    @Test("Meta Semanal conta apenas Sessões encerradas dentro da semana corrente")
    func progressoMetaSemanal() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let ref = Date(timeIntervalSince1970: 1_733_184_000) // semana fixa
        let s1 = SessaoSnapshot(iniciadaEm: ref, encerradaEm: ref.addingTimeInterval(1800))
        let s2Aberta = SessaoSnapshot(iniciadaEm: ref, encerradaEm: nil)
        let s3Antiga = SessaoSnapshot(iniciadaEm: ref.addingTimeInterval(-14 * 86400), encerradaEm: ref.addingTimeInterval(-14 * 86400 + 1800))

        let progresso = DomainRules.progressoMetaSemanal(meta: 4, sessoes: [s1, s2Aberta, s3Antiga], referencia: ref, calendar: cal)
        #expect(progresso.concluidas == 1)
        #expect(progresso.meta == 4)
        #expect(progresso.atingida == false)
    }

    @Test("Pré-preenchimento sugere última série da sessão atual ou do histórico")
    func sugestaoProximaSerie() {
        let historico = [
            SessaoSnapshot(
                iniciadaEm: Date(timeIntervalSince1970: 1000),
                encerradaEm: Date(timeIntervalSince1970: 2000),
                series: [SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 38, repeticoes: 10)]
            )
        ]
        let primeira = DomainRules.sugerirProximaSerie(
            exercicioID: supinoID,
            repeticoesAlvoMin: 8,
            seriesNaSessaoAtual: [],
            sessoesAnteriores: historico
        )
        #expect(primeira.cargaKg == 38)
        #expect(primeira.repeticoes == 10)

        let segunda = DomainRules.sugerirProximaSerie(
            exercicioID: supinoID,
            repeticoesAlvoMin: 8,
            seriesNaSessaoAtual: [SerieSnapshot(exercicioID: supinoID, exercicioNome: "Supino", cargaKg: 40, repeticoes: 12)],
            sessoesAnteriores: historico
        )
        #expect(segunda.cargaKg == 40)
        #expect(segunda.repeticoes == 12)
    }
}
