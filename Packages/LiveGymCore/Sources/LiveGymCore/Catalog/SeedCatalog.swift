import Foundation
import SwiftData

public struct ExercicioSeed: Sendable, Equatable {
    public let id: UUID
    public let nome: String
    public let grupoMuscular: GrupoMuscular

    public init(uuidString: String, nome: String, grupoMuscular: GrupoMuscular) {
        self.id = UUID(uuidString: uuidString)!
        self.nome = nome
        self.grupoMuscular = grupoMuscular
    }
}

public enum SeedCatalog {
    /// Catálogo inicial enxuto em português com UUIDs determinísticos (evita duplicação entre iPhone e Watch).
    public static let exerciciosIniciais: [ExercicioSeed] = [
        // Peito
        .init(uuidString: "10000000-0000-0000-0000-000000000001", nome: "Supino Reto com Barra", grupoMuscular: .peito),
        .init(uuidString: "10000000-0000-0000-0000-000000000002", nome: "Supino Inclinado com Halteres", grupoMuscular: .peito),
        .init(uuidString: "10000000-0000-0000-0000-000000000003", nome: "Supino Reto com Halteres", grupoMuscular: .peito),
        .init(uuidString: "10000000-0000-0000-0000-000000000004", nome: "Crucifixo na Máquina (Peck Deck)", grupoMuscular: .peito),
        .init(uuidString: "10000000-0000-0000-0000-000000000005", nome: "Cross Over Polia Alta", grupoMuscular: .peito),
        .init(uuidString: "10000000-0000-0000-0000-000000000006", nome: "Flexão de Braços", grupoMuscular: .peito),

        // Costas
        .init(uuidString: "10000000-0000-0000-0000-000000000011", nome: "Puxada Frontal Aberta", grupoMuscular: .costas),
        .init(uuidString: "10000000-0000-0000-0000-000000000012", nome: "Remada Curvada com Barra", grupoMuscular: .costas),
        .init(uuidString: "10000000-0000-0000-0000-000000000013", nome: "Remada Baixa no Triângulo", grupoMuscular: .costas),
        .init(uuidString: "10000000-0000-0000-0000-000000000014", nome: "Remada Unilateral (Serrote)", grupoMuscular: .costas),
        .init(uuidString: "10000000-0000-0000-0000-000000000015", nome: "Barra Fixa", grupoMuscular: .costas),
        .init(uuidString: "10000000-0000-0000-0000-000000000016", nome: "Pulldown na Polia", grupoMuscular: .costas),

        // Pernas
        .init(uuidString: "10000000-0000-0000-0000-000000000021", nome: "Agachamento Livre", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000022", nome: "Leg Press 45°", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000023", nome: "Cadeira Extensora", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000024", nome: "Mesa Flexora", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000025", nome: "Stiff com Barra", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000026", nome: "Afundo / Búlgaro", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000027", nome: "Elevação Pélvica", grupoMuscular: .pernas),
        .init(uuidString: "10000000-0000-0000-0000-000000000028", nome: "Panturrilha em Pé", grupoMuscular: .pernas),

        // Ombros
        .init(uuidString: "10000000-0000-0000-0000-000000000031", nome: "Desenvolvimento com Halteres", grupoMuscular: .ombros),
        .init(uuidString: "10000000-0000-0000-0000-000000000032", nome: "Elevação Lateral com Halteres", grupoMuscular: .ombros),
        .init(uuidString: "10000000-0000-0000-0000-000000000033", nome: "Elevação Lateral na Polia", grupoMuscular: .ombros),
        .init(uuidString: "10000000-0000-0000-0000-000000000034", nome: "Crucifixo Inverso", grupoMuscular: .ombros),
        .init(uuidString: "10000000-0000-0000-0000-000000000035", nome: "Face Pull na Polia", grupoMuscular: .ombros),

        // Bíceps
        .init(uuidString: "10000000-0000-0000-0000-000000000041", nome: "Rosca Direta com Barra", grupoMuscular: .biceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000042", nome: "Rosca Alternada com Halteres", grupoMuscular: .biceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000043", nome: "Rosca Martelo", grupoMuscular: .biceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000044", nome: "Rosca Scott", grupoMuscular: .biceps),

        // Tríceps
        .init(uuidString: "10000000-0000-0000-0000-000000000051", nome: "Tríceps Corda na Polia", grupoMuscular: .triceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000052", nome: "Tríceps Testa com Barra W", grupoMuscular: .triceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000053", nome: "Tríceps Francês", grupoMuscular: .triceps),
        .init(uuidString: "10000000-0000-0000-0000-000000000054", nome: "Mergulho nas Paralelas", grupoMuscular: .triceps),

        // Abdômen
        .init(uuidString: "10000000-0000-0000-0000-000000000061", nome: "Abdominal Supra na Polia", grupoMuscular: .abdomen),
        .init(uuidString: "10000000-0000-0000-0000-000000000062", nome: "Elevação de Pernas na Barra", grupoMuscular: .abdomen),
        .init(uuidString: "10000000-0000-0000-0000-000000000063", nome: "Abdominal Infra no Solo", grupoMuscular: .abdomen)
    ]

    @MainActor
    public static func seedIfNeeded(in context: ModelContext) throws {
        let existentes = try context.fetch(FetchDescriptor<Exercicio>())
        let mapaExistentes = Dictionary(uniqueKeysWithValues: existentes.map { ($0.id, $0) })

        for item in exerciciosIniciais {
            if let existente = mapaExistentes[item.id] {
                if !existente.customizado {
                    existente.suportaDeteccaoRepeticoes = Exercicio.padraoDeteccao(para: item.grupoMuscular)
                }
            } else {
                let exercicio = Exercicio(
                    id: item.id,
                    nome: item.nome,
                    grupoMuscular: item.grupoMuscular,
                    customizado: false
                )
                context.insert(exercicio)
            }
        }
        try context.save()
    }
}
