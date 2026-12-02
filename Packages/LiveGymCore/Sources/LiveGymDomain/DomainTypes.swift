import Foundation

public enum GrupoMuscular: String, Codable, CaseIterable, Sendable, Identifiable {
    case peito = "Peito"
    case costas = "Costas"
    case pernas = "Pernas"
    case ombros = "Ombros"
    case biceps = "Bíceps"
    case triceps = "Tríceps"
    case abdomen = "Abdômen"
    case outro = "Outro"

    public var id: String { rawValue }
}

public enum TipoSerie: String, Codable, CaseIterable, Sendable {
    case aquecimento = "Aquecimento"
    case valida = "Válida"
}

public struct RecordePessoal: Equatable, Sendable, Codable {
    public let exercicioID: UUID
    public let cargaKg: Double?
    public let repeticoes: Int
    public let data: Date

    public init(exercicioID: UUID, cargaKg: Double?, repeticoes: Int, data: Date) {
        self.exercicioID = exercicioID
        self.cargaKg = cargaKg
        self.repeticoes = repeticoes
        self.data = data
    }

    /// Retorna true se `lhs` supera `rhs` (maior carga, ou mesma carga com mais repetições).
    public func supera(_ outro: RecordePessoal) -> Bool {
        let cargaA = cargaKg ?? 0
        let cargaB = outro.cargaKg ?? 0
        if cargaA != cargaB {
            return cargaA > cargaB
        }
        return repeticoes > outro.repeticoes
    }

    public var descricaoCurta: String {
        if let carga = cargaKg, carga > 0 {
            let formatted = carga.truncatingRemainder(dividingBy: 1) == 0
                ? "\(Int(carga))"
                : String(format: "%.1f", carga)
            return "\(formatted) kg × \(repeticoes)"
        }
        return "\(repeticoes) reps"
    }
}

public enum TendenciaExercicio: Equatable, Sendable {
    case recordePessoal(deltaTexto: String)
    case subiu(deltaTexto: String)
    case manteve
    case caiu
    case primeiraVez
}

public struct ProgressoSemanal: Equatable, Sendable {
    public let meta: Int
    public let concluidas: Int

    public init(meta: Int, concluidas: Int) {
        self.meta = max(1, meta)
        self.concluidas = max(0, concluidas)
    }

    public var atingida: Bool { concluidas >= meta }
    public var percentual: Double { min(1.0, Double(concluidas) / Double(meta)) }
}

public struct SugestaoSerie: Equatable, Sendable {
    public let cargaKg: Double?
    public let repeticoes: Int
    public let tipo: TipoSerie

    public init(cargaKg: Double?, repeticoes: Int, tipo: TipoSerie = .valida) {
        self.cargaKg = cargaKg
        self.repeticoes = repeticoes
        self.tipo = tipo
    }
}

public struct PontoProgressao: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let data: Date
    public let cargaKg: Double
    public let repeticoes: Int
    public let ehPR: Bool

    public init(id: UUID = UUID(), data: Date, cargaKg: Double, repeticoes: Int, ehPR: Bool) {
        self.id = id
        self.data = data
        self.cargaKg = cargaKg
        self.repeticoes = repeticoes
        self.ehPR = ehPR
    }
}
