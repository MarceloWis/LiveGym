import Foundation
import SwiftData
@_exported import LiveGymDomain

/// Modelos SwiftData estritamente compatíveis com CloudKit (ADR-0001):
/// - Todos os atributos possuem valor padrão.
/// - Todos os relacionamentos são opcionais.
/// - Sem `@Attribute(.unique)` (deduplicação garantida por UUID na camada de aplicação).

@Model
public final class Plano {
    public var id: UUID = UUID()
    public var nome: String = ""
    public var ativo: Bool = true
    public var atualizadoEm: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Rotina.plano)
    public var rotinas: [Rotina]? = []

    public init(
        id: UUID = UUID(),
        nome: String,
        ativo: Bool = true,
        atualizadoEm: Date = Date()
    ) {
        self.id = id
        self.nome = nome
        self.ativo = ativo
        self.atualizadoEm = atualizadoEm
    }

    public var rotinasOrdenadas: [Rotina] {
        (rotinas ?? []).sorted { $0.ordem < $1.ordem }
    }
}

@Model
public final class Rotina {
    public var id: UUID = UUID()
    public var nome: String = ""
    public var ordem: Int = 0
    public var atualizadoEm: Date = Date()

    public var plano: Plano?

    @Relationship(deleteRule: .cascade, inverse: \Prescricao.rotina)
    public var prescricoes: [Prescricao]? = []

    public init(
        id: UUID = UUID(),
        nome: String,
        ordem: Int = 0,
        plano: Plano? = nil,
        atualizadoEm: Date = Date()
    ) {
        self.id = id
        self.nome = nome
        self.ordem = ordem
        self.plano = plano
        self.atualizadoEm = atualizadoEm
    }

    public var prescricoesOrdenadas: [Prescricao] {
        (prescricoes ?? []).sorted { $0.ordem < $1.ordem }
    }
}

@Model
public final class Exercicio {
    public var id: UUID = UUID()
    public var nome: String = ""
    public var grupoMuscularRaw: String = GrupoMuscular.outro.rawValue
    public var customizado: Bool = false
    public var suportaDeteccaoRepeticoes: Bool = false

    public var grupoMuscular: GrupoMuscular {
        get { GrupoMuscular(rawValue: grupoMuscularRaw) ?? .outro }
        set { grupoMuscularRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        nome: String,
        grupoMuscular: GrupoMuscular,
        customizado: Bool = false,
        suportaDeteccaoRepeticoes: Bool? = nil
    ) {
        self.id = id
        self.nome = nome
        self.grupoMuscularRaw = grupoMuscular.rawValue
        self.customizado = customizado
        self.suportaDeteccaoRepeticoes = suportaDeteccaoRepeticoes ?? Self.padraoDeteccao(para: grupoMuscular)
    }

    public static func padraoDeteccao(para grupo: GrupoMuscular) -> Bool {
        switch grupo {
        case .peito, .costas, .ombros, .biceps, .triceps:
            return true
        case .pernas, .abdomen, .outro:
            return false
        }
    }
}

@Model
public final class Prescricao {
    public var id: UUID = UUID()
    public var ordem: Int = 0
    public var exercicioID: UUID = UUID()
    public var exercicioNomeSnapshot: String = ""
    public var seriesAlvo: Int = 3
    public var repeticoesMin: Int = 8
    public var repeticoesMax: Int = 12
    public var descansoSegundos: Int = 90

    public var rotina: Rotina?

    public init(
        id: UUID = UUID(),
        ordem: Int = 0,
        exercicioID: UUID,
        exercicioNomeSnapshot: String,
        seriesAlvo: Int = 3,
        repeticoesMin: Int = 8,
        repeticoesMax: Int = 12,
        descansoSegundos: Int = 90,
        rotina: Rotina? = nil
    ) {
        self.id = id
        self.ordem = ordem
        self.exercicioID = exercicioID
        self.exercicioNomeSnapshot = exercicioNomeSnapshot
        self.seriesAlvo = seriesAlvo
        self.repeticoesMin = repeticoesMin
        self.repeticoesMax = max(repeticoesMin, repeticoesMax)
        self.descansoSegundos = descansoSegundos
        self.rotina = rotina
    }

    public var faixaRepeticoesTexto: String {
        repeticoesMin == repeticoesMax ? "\(repeticoesMin)" : "\(repeticoesMin)–\(repeticoesMax)"
    }
}

@Model
public final class Sessao {
    public var id: UUID = UUID()
    public var rotinaID: UUID?
    public var rotinaNomeSnapshot: String = "Sessão Livre"
    public var iniciadaEm: Date = Date()
    public var encerradaEm: Date?

    @Relationship(deleteRule: .cascade, inverse: \Serie.sessao)
    public var series: [Serie]? = []

    public init(
        id: UUID = UUID(),
        rotinaID: UUID? = nil,
        rotinaNomeSnapshot: String = "Sessão Livre",
        iniciadaEm: Date = Date(),
        encerradaEm: Date? = nil
    ) {
        self.id = id
        self.rotinaID = rotinaID
        self.rotinaNomeSnapshot = rotinaNomeSnapshot
        self.iniciadaEm = iniciadaEm
        self.encerradaEm = encerradaEm
    }

    public var ehSessaoLivre: Bool { rotinaID == nil }

    public var seriesOrdenadas: [Serie] {
        (series ?? []).sorted { $0.registradaEm < $1.registradaEm }
    }

    public var seriesValidas: [Serie] {
        seriesOrdenadas.filter { $0.tipo == .valida }
    }

    public var duracaoSegundos: TimeInterval {
        let fim = encerradaEm ?? Date()
        return max(0, fim.timeIntervalSince(iniciadaEm))
    }
}

@Model
public final class Serie {
    public var id: UUID = UUID()
    public var exercicioID: UUID = UUID()
    public var exercicioNomeSnapshot: String = ""
    public var cargaKg: Double?
    public var repeticoes: Int = 10
    public var repeticoesDetectadas: Int?
    public var tipoRaw: String = TipoSerie.valida.rawValue
    public var registradaEm: Date = Date()

    public var sessao: Sessao?

    public var tipo: TipoSerie {
        get { TipoSerie(rawValue: tipoRaw) ?? .valida }
        set { tipoRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        exercicioID: UUID,
        exercicioNomeSnapshot: String,
        cargaKg: Double?,
        repeticoes: Int,
        repeticoesDetectadas: Int? = nil,
        tipo: TipoSerie = .valida,
        registradaEm: Date = Date(),
        sessao: Sessao? = nil
    ) {
        self.id = id
        self.exercicioID = exercicioID
        self.exercicioNomeSnapshot = exercicioNomeSnapshot
        self.cargaKg = cargaKg
        self.repeticoes = repeticoes
        self.repeticoesDetectadas = repeticoesDetectadas
        self.tipoRaw = tipo.rawValue
        self.registradaEm = registradaEm
        self.sessao = sessao
    }
}

public enum LiveGymSchema {
    public static var models: [any PersistentModel.Type] {
        [
            Plano.self,
            Rotina.self,
            Exercicio.self,
            Prescricao.self,
            Sessao.self,
            Serie.self
        ]
    }
}
