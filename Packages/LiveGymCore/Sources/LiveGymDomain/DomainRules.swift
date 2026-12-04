import Foundation

public struct SerieSnapshot: Equatable, Sendable, Codable {
    public let id: UUID
    public let exercicioID: UUID
    public let exercicioNome: String
    public let cargaKg: Double?
    public let repeticoes: Int
    public let repeticoesDetectadas: Int?
    public let tipo: TipoSerie
    public let registradaEm: Date

    public init(
        id: UUID = UUID(),
        exercicioID: UUID,
        exercicioNome: String,
        cargaKg: Double?,
        repeticoes: Int,
        repeticoesDetectadas: Int? = nil,
        tipo: TipoSerie = .valida,
        registradaEm: Date = Date()
    ) {
        self.id = id
        self.exercicioID = exercicioID
        self.exercicioNome = exercicioNome
        self.cargaKg = cargaKg
        self.repeticoes = repeticoes
        self.repeticoesDetectadas = repeticoesDetectadas
        self.tipo = tipo
        self.registradaEm = registradaEm
    }
}

public struct SessaoSnapshot: Equatable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let rotinaID: UUID?
    public let rotinaNome: String
    public let iniciadaEm: Date
    public let encerradaEm: Date?
    public let series: [SerieSnapshot]

    public init(
        id: UUID = UUID(),
        rotinaID: UUID? = nil,
        rotinaNome: String = "Sessão Livre",
        iniciadaEm: Date = Date(),
        encerradaEm: Date? = nil,
        series: [SerieSnapshot] = []
    ) {
        self.id = id
        self.rotinaID = rotinaID
        self.rotinaNome = rotinaNome
        self.iniciadaEm = iniciadaEm
        self.encerradaEm = encerradaEm
        self.series = series
    }

    public var seriesValidas: [SerieSnapshot] {
        series.filter { $0.tipo == .valida }
    }
}

public enum DomainRules {
    /// Melhor Série Válida de um Exercício em uma lista de séries.
    public static func melhorSerieValida(
        exercicioID: UUID,
        em series: [SerieSnapshot]
    ) -> RecordePessoal? {
        var melhor: RecordePessoal?
        for serie in series where serie.exercicioID == exercicioID && serie.tipo == .valida {
            let candidato = RecordePessoal(
                exercicioID: exercicioID,
                cargaKg: serie.cargaKg,
                repeticoes: serie.repeticoes,
                data: serie.registradaEm
            )
            if let atual = melhor {
                if candidato.supera(atual) { melhor = candidato }
            } else {
                melhor = candidato
            }
        }
        return melhor
    }

    /// Calcula o Recorde Pessoal (PR) histórico de um Exercício considerando apenas Séries Válidas.
    public static func calcularRecordePessoal(
        exercicioID: UUID,
        em sessoes: [SessaoSnapshot]
    ) -> RecordePessoal? {
        let todasSeries = sessoes.flatMap(\.series)
        return melhorSerieValida(exercicioID: exercicioID, em: todasSeries)
    }

    /// Compara a melhor Série Válida da Sessão atual contra o histórico anterior daquele Exercício.
    public static func compararTendencia(
        exercicioID: UUID,
        sessaoAtual: SessaoSnapshot,
        historicoAnterior: [SessaoSnapshot]
    ) -> TendenciaExercicio {
        guard let melhorAtual = melhorSerieValida(exercicioID: exercicioID, em: sessaoAtual.series) else {
            return .primeiraVez
        }
        guard let prAnterior = calcularRecordePessoal(exercicioID: exercicioID, em: historicoAnterior) else {
            return .primeiraVez
        }

        let cargaAtual = melhorAtual.cargaKg ?? 0
        let cargaPrev = prAnterior.cargaKg ?? 0

        if melhorAtual.supera(prAnterior) {
            if cargaAtual > cargaPrev {
                let diff = cargaAtual - cargaPrev
                let texto = diff.truncatingRemainder(dividingBy: 1) == 0 ? "+\(Int(diff)) kg" : String(format: "+%.1f kg", diff)
                return .recordePessoal(deltaTexto: texto)
            } else {
                return .recordePessoal(deltaTexto: "+\(melhorAtual.repeticoes - prAnterior.repeticoes) reps")
            }
        }

        // Compara também com a última sessão em que o exercício foi feito
        let ultimaSessao = historicoAnterior
            .sorted { $0.iniciadaEm > $1.iniciadaEm }
            .first { melhorSerieValida(exercicioID: exercicioID, em: $0.series) != nil }

        guard let melhorUltima = ultimaSessao.flatMap({ melhorSerieValida(exercicioID: exercicioID, em: $0.series) }) else {
            return .manteve
        }

        if melhorAtual.supera(melhorUltima) {
            let diffCarga = cargaAtual - (melhorUltima.cargaKg ?? 0)
            if diffCarga > 0 {
                let texto = diffCarga.truncatingRemainder(dividingBy: 1) == 0 ? "+\(Int(diffCarga)) kg" : String(format: "+%.1f kg", diffCarga)
                return .subiu(deltaTexto: texto)
            }
            return .subiu(deltaTexto: "+\(melhorAtual.repeticoes - melhorUltima.repeticoes) reps")
        }

        if melhorUltima.supera(melhorAtual) {
            return .caiu
        }
        return .manteve
    }

    /// Sugere a próxima Rotina em rotação com base na última Sessão vinculada a uma Rotina do Plano.
    public static func proximaRotinaID(
        rotinasOrdenadasIDs: [UUID],
        sessoes: [SessaoSnapshot]
    ) -> UUID? {
        guard !rotinasOrdenadasIDs.isEmpty else { return nil }
        let setIDs = Set(rotinasOrdenadasIDs)
        let ultimaComRotina = sessoes
            .sorted { $0.iniciadaEm > $1.iniciadaEm }
            .first { sessao in
                guard let rid = sessao.rotinaID else { return false }
                return setIDs.contains(rid)
            }

        guard let ultimaID = ultimaComRotina?.rotinaID,
              let idx = rotinasOrdenadasIDs.firstIndex(of: ultimaID) else {
            return rotinasOrdenadasIDs.first
        }
        let proximoIdx = (idx + 1) % rotinasOrdenadasIDs.count
        return rotinasOrdenadasIDs[proximoIdx]
    }

    /// Calcula quantas Sessões foram concluídas na semana da data de referência.
    public static func progressoMetaSemanal(
        meta: Int,
        sessoes: [SessaoSnapshot],
        referencia: Date = Date(),
        calendar: Calendar = .current
    ) -> ProgressoSemanal {
        guard let intervalo = calendar.dateInterval(of: .weekOfYear, for: referencia) else {
            return ProgressoSemanal(meta: meta, concluidas: 0)
        }
        let concluidas = sessoes.filter { sessao in
            sessao.encerradaEm != nil && intervalo.contains(sessao.iniciadaEm)
        }.count
        return ProgressoSemanal(meta: meta, concluidas: concluidas)
    }

    /// Deduplica Sessões por UUID estável (mantendo a versão com mais séries ou mais recente).
    public static func deduplicarSessoesPorUUID(_ sessoes: [SessaoSnapshot]) -> [SessaoSnapshot] {
        var porID: [UUID: SessaoSnapshot] = [:]
        for sessao in sessoes {
            if let existente = porID[sessao.id] {
                if sessao.series.count > existente.series.count {
                    porID[sessao.id] = sessao
                }
            } else {
                porID[sessao.id] = sessao
            }
        }
        return porID.values.sorted { $0.iniciadaEm > $1.iniciadaEm }
    }

    /// Pré-preenchimento inteligente da próxima Série no Apple Watch.
    public static func sugerirProximaSerie(
        exercicioID: UUID,
        repeticoesAlvoMin: Int,
        seriesNaSessaoAtual: [SerieSnapshot],
        sessoesAnteriores: [SessaoSnapshot]
    ) -> SugestaoSerie {
        if let ultimaAtual = seriesNaSessaoAtual.last(where: { $0.exercicioID == exercicioID }) {
            return SugestaoSerie(cargaKg: ultimaAtual.cargaKg, repeticoes: ultimaAtual.repeticoes, tipo: .valida)
        }
        let ultimaHistorica = sessoesAnteriores
            .sorted { $0.iniciadaEm > $1.iniciadaEm }
            .compactMap { melhorSerieValida(exercicioID: exercicioID, em: $0.series) }
            .first

        if let hist = ultimaHistorica {
            return SugestaoSerie(cargaKg: hist.cargaKg, repeticoes: hist.repeticoes, tipo: .valida)
        }
        return SugestaoSerie(cargaKg: nil, repeticoes: repeticoesAlvoMin, tipo: .valida)
    }

    /// Gera série temporal da melhor Série Válida por Sessão para o gráfico simples no iPhone.
    public static func historicoProgressao(
        exercicioID: UUID,
        sessoes: [SessaoSnapshot]
    ) -> [PontoProgressao] {
        let ordenadas = sessoes.sorted { $0.iniciadaEm < $1.iniciadaEm }
        var prAtual: RecordePessoal?
        var pontos: [PontoProgressao] = []

        for sessao in ordenadas {
            guard let melhor = melhorSerieValida(exercicioID: exercicioID, em: sessao.series) else { continue }
            let ehPR: Bool
            if let pr = prAtual {
                ehPR = melhor.supera(pr)
                if ehPR { prAtual = melhor }
            } else {
                ehPR = true
                prAtual = melhor
            }
            pontos.append(
                PontoProgressao(
                    id: sessao.id,
                    data: sessao.iniciadaEm,
                    cargaKg: melhor.cargaKg ?? 0,
                    repeticoes: melhor.repeticoes,
                    ehPR: ehPR
                )
            )
        }
        return pontos
    }
}
