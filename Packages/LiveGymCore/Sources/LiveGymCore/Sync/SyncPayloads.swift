import Foundation
import SwiftData

public struct ExercicioSyncPayload: Codable, Equatable, Sendable {
    public let id: UUID
    public let nome: String
    public let grupoMuscular: GrupoMuscular
    public let customizado: Bool

    public init(id: UUID, nome: String, grupoMuscular: GrupoMuscular, customizado: Bool) {
        self.id = id
        self.nome = nome
        self.grupoMuscular = grupoMuscular
        self.customizado = customizado
    }
}

public struct PrescricaoSyncPayload: Codable, Equatable, Sendable {
    public let id: UUID
    public let ordem: Int
    public let exercicioID: UUID
    public let exercicioNome: String
    public let seriesAlvo: Int
    public let repeticoesMin: Int
    public let repeticoesMax: Int
    public let descansoSegundos: Int

    public init(
        id: UUID,
        ordem: Int,
        exercicioID: UUID,
        exercicioNome: String,
        seriesAlvo: Int,
        repeticoesMin: Int,
        repeticoesMax: Int,
        descansoSegundos: Int
    ) {
        self.id = id
        self.ordem = ordem
        self.exercicioID = exercicioID
        self.exercicioNome = exercicioNome
        self.seriesAlvo = seriesAlvo
        self.repeticoesMin = repeticoesMin
        self.repeticoesMax = repeticoesMax
        self.descansoSegundos = descansoSegundos
    }
}

public struct RotinaSyncPayload: Codable, Equatable, Sendable {
    public let id: UUID
    public let nome: String
    public let ordem: Int
    public let prescricoes: [PrescricaoSyncPayload]

    public init(id: UUID, nome: String, ordem: Int, prescricoes: [PrescricaoSyncPayload]) {
        self.id = id
        self.nome = nome
        self.ordem = ordem
        self.prescricoes = prescricoes
    }
}

public struct PlanoSyncPayload: Codable, Equatable, Sendable {
    public let id: UUID
    public let nome: String
    public let atualizadoEm: Date
    public let rotinas: [RotinaSyncPayload]

    public init(id: UUID, nome: String, atualizadoEm: Date, rotinas: [RotinaSyncPayload]) {
        self.id = id
        self.nome = nome
        self.atualizadoEm = atualizadoEm
        self.rotinas = rotinas
    }
}

public struct WatchContextPayload: Codable, Equatable, Sendable {
    public let planoAtivo: PlanoSyncPayload?
    public let exercicios: [ExercicioSyncPayload]
    public let metaSemanal: Int

    public init(planoAtivo: PlanoSyncPayload?, exercicios: [ExercicioSyncPayload], metaSemanal: Int) {
        self.planoAtivo = planoAtivo
        self.exercicios = exercicios
        self.metaSemanal = metaSemanal
    }
}

public enum SyncMerger {
    /// Importa uma Sessão recebida via WatchConnectivity de forma idempotente por UUID.
    @MainActor
    public static func importarSessao(_ snapshot: SessaoSnapshot, em context: ModelContext) throws {
        let targetID = snapshot.id
        let descriptor = FetchDescriptor<Sessao>(predicate: #Predicate { $0.id == targetID })
        if let existente = try context.fetch(descriptor).first {
            // Já existe (ex.: sincronizada via CloudKit) — só atualiza se a recebida tiver mais séries
            if (existente.series?.count ?? 0) >= snapshot.series.count {
                return
            }
            for s in existente.series ?? [] {
                context.delete(s)
            }
            existente.encerradaEm = snapshot.encerradaEm
            existente.series = snapshot.series.map { dto in
                Serie(
                    id: dto.id,
                    exercicioID: dto.exercicioID,
                    exercicioNomeSnapshot: dto.exercicioNome,
                    cargaKg: dto.cargaKg,
                    repeticoes: dto.repeticoes,
                    tipo: dto.tipo,
                    registradaEm: dto.registradaEm,
                    sessao: existente
                )
            }
        } else {
            let nova = Sessao(
                id: snapshot.id,
                rotinaID: snapshot.rotinaID,
                rotinaNomeSnapshot: snapshot.rotinaNome,
                iniciadaEm: snapshot.iniciadaEm,
                encerradaEm: snapshot.encerradaEm
            )
            context.insert(nova)
            for dto in snapshot.series {
                let serie = Serie(
                    id: dto.id,
                    exercicioID: dto.exercicioID,
                    exercicioNomeSnapshot: dto.exercicioNome,
                    cargaKg: dto.cargaKg,
                    repeticoes: dto.repeticoes,
                    tipo: dto.tipo,
                    registradaEm: dto.registradaEm,
                    sessao: nova
                )
                context.insert(serie)
            }
        }
        try context.save()
    }

    /// Aplica o Plano ativo e catálogo recebidos no Watch (last-write-wins).
    @MainActor
    public static func aplicarContexto(_ payload: WatchContextPayload, em context: ModelContext) throws {
        let exerciciosExistentes = try context.fetch(FetchDescriptor<Exercicio>())
        let mapaEx = Dictionary(uniqueKeysWithValues: exerciciosExistentes.map { ($0.id, $0) })
        for dto in payload.exercicios {
            if let ex = mapaEx[dto.id] {
                ex.nome = dto.nome
                ex.grupoMuscular = dto.grupoMuscular
            } else {
                context.insert(Exercicio(id: dto.id, nome: dto.nome, grupoMuscular: dto.grupoMuscular, customizado: dto.customizado))
            }
        }

        if let planoDTO = payload.planoAtivo {
            let planos = try context.fetch(FetchDescriptor<Plano>())
            for p in planos where p.id != planoDTO.id {
                p.ativo = false
            }
            let plano: Plano
            if let existente = planos.first(where: { $0.id == planoDTO.id }) {
                if existente.atualizadoEm > planoDTO.atualizadoEm {
                    try context.save()
                    return
                }
                plano = existente
                plano.nome = planoDTO.nome
                plano.ativo = true
                plano.atualizadoEm = planoDTO.atualizadoEm
                for r in plano.rotinas ?? [] { context.delete(r) }
            } else {
                plano = Plano(id: planoDTO.id, nome: planoDTO.nome, ativo: true, atualizadoEm: planoDTO.atualizadoEm)
                context.insert(plano)
            }

            for rDTO in planoDTO.rotinas {
                let rotina = Rotina(id: rDTO.id, nome: rDTO.nome, ordem: rDTO.ordem, plano: plano, atualizadoEm: planoDTO.atualizadoEm)
                context.insert(rotina)
                for pDTO in rDTO.prescricoes {
                    let presc = Prescricao(
                        id: pDTO.id,
                        ordem: pDTO.ordem,
                        exercicioID: pDTO.exercicioID,
                        exercicioNomeSnapshot: pDTO.exercicioNome,
                        seriesAlvo: pDTO.seriesAlvo,
                        repeticoesMin: pDTO.repeticoesMin,
                        repeticoesMax: pDTO.repeticoesMax,
                        descansoSegundos: pDTO.descansoSegundos,
                        rotina: rotina
                    )
                    context.insert(presc)
                }
            }
        }
        try context.save()
    }
}
