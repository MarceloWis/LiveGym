import SwiftUI
import SwiftData
import Charts
import LiveGymCore

/// Painel de Evolução no iPhone — Variação C · Por Rotina + Resumo pós-Sessão
struct ProgressDashboardView: View {
    @Query(filter: #Predicate<Plano> { $0.ativo == true }) private var planosAtivos: [Plano]
    @Query(sort: \Sessao.iniciadaEm, order: .reverse) private var sessoes: [Sessao]
    @AppStorage("livegym_meta_semanal") private var metaSemanal: Int = 4

    private var planoAtivo: Plano? { planosAtivos.first }

    private var snapshots: [SessaoSnapshot] {
        DomainRules.deduplicarSessoesPorUUID(
            sessoes.map { s in
                SessaoSnapshot(
                    id: s.id,
                    rotinaID: s.rotinaID,
                    rotinaNome: s.rotinaNomeSnapshot,
                    iniciadaEm: s.iniciadaEm,
                    encerradaEm: s.encerradaEm,
                    series: s.seriesOrdenadas.map {
                        SerieSnapshot(
                            id: $0.id,
                            exercicioID: $0.exercicioID,
                            exercicioNome: $0.exercicioNomeSnapshot,
                            cargaKg: $0.cargaKg,
                            repeticoes: $0.repeticoes,
                            tipo: $0.tipo,
                            registradaEm: $0.registradaEm
                        )
                    }
                )
            }
        )
    }

    private var progressoSemana: ProgressoSemanal {
        DomainRules.progressoMetaSemanal(meta: metaSemanal, sessoes: snapshots)
    }

    var body: some View {
        NavigationStack {
            List {
                // Card compacto de Consistência (Meta Semanal)
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Consistência")
                                    .font(.headline)
                                Stepper("Meta: \(metaSemanal)x/semana", value: $metaSemanal, in: 1...7)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(progressoSemana.concluidas)/\(progressoSemana.meta)")
                                .font(.title2.bold())
                                .foregroundStyle(progressoSemana.atingida ? .green : .primary)
                        }

                        HStack(spacing: 6) {
                            ForEach(0..<progressoSemana.meta, id: \.self) { idx in
                                Capsule()
                                    .fill(idx < progressoSemana.concluidas ? Color.green : Color.secondary.opacity(0.25))
                                    .frame(height: 8)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Última Sessão (acesso rápido ao Resumo pós-Sessão)
                if let ultima = snapshots.first(where: { $0.encerradaEm != nil }) {
                    Section("Última Sessão") {
                        NavigationLink {
                            PostSessionSummaryView(
                                sessao: ultima,
                                historicoAnterior: snapshots.filter { $0.id != ultima.id && $0.iniciadaEm < ultima.iniciadaEm },
                                progressoSemana: progressoSemana
                            )
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ultima.rotinaNome)
                                        .font(.headline)
                                    Text("\(ultima.seriesValidas.count) séries válidas · \(ultima.iniciadaEm.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("Ver resumo")
                                    .font(.caption.bold())
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }

                // Variação C · Evolução agrupada por Rotina do Plano ativo
                if let plano = planoAtivo {
                    ForEach(plano.rotinasOrdenadas) { rotina in
                        Section(rotina.nome) {
                            ForEach(rotina.prescricoesOrdenadas) { presc in
                                let pr = DomainRules.calcularRecordePessoal(exercicioID: presc.exercicioID, em: snapshots)
                                NavigationLink {
                                    ExerciseProgressDetailView(
                                        exercicioID: presc.exercicioID,
                                        exercicioNome: presc.exercicioNomeSnapshot,
                                        sessoes: snapshots
                                    )
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(presc.exercicioNomeSnapshot)
                                                .font(.subheadline.bold())
                                            Text(pr?.descricaoCurta ?? "Sem registro ainda")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if pr != nil {
                                            Image(systemName: "trophy.fill")
                                                .font(.caption)
                                                .foregroundStyle(.orange)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Evolução")
        }
    }
}

struct ExerciseProgressDetailView: View {
    let exercicioID: UUID
    let exercicioNome: String
    let sessoes: [SessaoSnapshot]

    private var pontos: [PontoProgressao] {
        DomainRules.historicoProgressao(exercicioID: exercicioID, sessoes: sessoes)
    }

    private var prAtual: RecordePessoal? {
        DomainRules.calcularRecordePessoal(exercicioID: exercicioID, em: sessoes)
    }

    var body: some View {
        List {
            if let pr = prAtual {
                Section("Recorde Pessoal (PR)") {
                    HStack {
                        Text(pr.descricaoCurta)
                            .font(.title2.bold())
                        Spacer()
                        Text(pr.data.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Melhor Série Válida por Sessão") {
                if pontos.isEmpty {
                    Text("Nenhuma Série Válida registrada ainda.")
                        .foregroundStyle(.secondary)
                } else {
                    Chart(pontos) { ponto in
                        BarMark(
                            x: .value("Data", ponto.data, unit: .day),
                            y: .value("Carga (kg)", ponto.cargaKg)
                        )
                        .foregroundStyle(ponto.ehPR ? Color.orange : Color.blue)
                        .cornerRadius(6)
                    }
                    .frame(height: 180)
                    .padding(.vertical, 8)
                }
            }
        }
        .navigationTitle(exercicioNome)
    }
}

struct PostSessionSummaryView: View {
    let sessao: SessaoSnapshot
    let historicoAnterior: [SessaoSnapshot]
    let progressoSemana: ProgressoSemanal

    private var exerciciosUnicos: [(id: UUID, nome: String)] {
        var vistos = Set<UUID>()
        var lista: [(UUID, String)] = []
        for s in sessao.seriesValidas where !vistos.contains(s.exercicioID) {
            vistos.insert(s.exercicioID)
            lista.append((s.exercicioID, s.exercicioNome))
        }
        return lista
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(sessao.rotinaNome)
                        .font(.title2.bold())
                    let minutos = Int(((sessao.encerradaEm ?? Date()).timeIntervalSince(sessao.iniciadaEm)) / 60)
                    Text("\(minutos) min · \(sessao.seriesValidas.count) séries válidas · Meta \(progressoSemana.concluidas)/\(progressoSemana.meta)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Comparativo com a última execução") {
                ForEach(exerciciosUnicos, id: \.id) { ex in
                    let melhor = DomainRules.melhorSerieValida(exercicioID: ex.id, em: sessao.series)
                    let tendencia = DomainRules.compararTendencia(
                        exercicioID: ex.id,
                        sessaoAtual: sessao,
                        historicoAnterior: historicoAnterior
                    )
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ex.nome).font(.subheadline.bold())
                            Text(melhor?.descricaoCurta ?? "—")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        tendenciaBadge(tendencia)
                    }
                }
            }
        }
        .navigationTitle("Resumo da Sessão")
    }

    @ViewBuilder
    private func tendenciaBadge(_ tendencia: TendenciaExercicio) -> some View {
        switch tendencia {
        case .recordePessoal(let delta):
            Text("🏆 PR \(delta)")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.orange.opacity(0.2))
                .foregroundStyle(.orange)
                .clipShape(Capsule())
        case .subiu(let delta):
            Text("↑ \(delta)")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.2))
                .foregroundStyle(.green)
                .clipShape(Capsule())
        case .manteve:
            Text("= Manteve")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .caiu:
            Text("↓ Abaixo")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .primeiraVez:
            Text("Novo")
                .font(.caption)
                .foregroundStyle(.blue)
        }
    }
}
