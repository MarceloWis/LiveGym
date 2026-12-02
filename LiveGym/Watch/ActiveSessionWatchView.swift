import SwiftUI
import SwiftData
import LiveGymCore

/// Fluxo principal de Sessão no Apple Watch — Variação A · Foco Total
struct ActiveSessionWatchView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(WorkoutSessionManager.self) private var workoutManager

    @Query(sort: \Exercicio.nome) private var catalogo: [Exercicio]
    @Query(sort: \Sessao.iniciadaEm, order: .reverse) private var historicoSessoes: [Sessao]

    let sessao: Sessao
    let rotina: Rotina?
    let onEncerrar: () -> Void

    struct ItemExercicio: Identifiable {
        let id: UUID
        let nome: String
        let seriesAlvo: Int
        let faixaReps: String
        let repsMin: Int
        let descansoSegundos: Int
    }

    enum FocoCoroa { case carga, reps }

    @State private var itens: [ItemExercicio] = []
    @State private var indiceAtual: Int = 0
    @State private var cargaDraft: Double = 20
    @State private var repsDraft: Int = 10
    @State private var tipoDraft: TipoSerie = .valida
    @State private var focoCoroa: FocoCoroa = .carga
    @State private var coroaValor: Double = 20
    @State private var abaSelecionada: Int = 0
    @State private var mostrandoResumo: Bool = false
    @State private var mostrandoCatalogo: Bool = false

    private var itemAtual: ItemExercicio? {
        guard itens.indices.contains(indiceAtual) else { return nil }
        return itens[indiceAtual]
    }

    var body: some View {
        if mostrandoResumo {
            resumoPosSessaoView
        } else {
            TabView(selection: $abaSelecionada) {
                telaPrincipalSerieOuDescanso
                    .tag(0)

                listaExerciciosView
                    .tag(1)

                controlesSessaoView
                    .tag(2)
            }
            .tabViewStyle(.page)
            .onAppear {
                carregarItensIniciais()
                workoutManager.onDescansoConcluido = {
                    avancarSeConcluiuExercicio()
                }
            }
            .sheet(isPresented: $mostrandoCatalogo) {
                NavigationStack {
                    List(catalogo) { ex in
                        Button(ex.nome) {
                            adicionarExercicioAvulso(ex)
                            mostrandoCatalogo = false
                        }
                    }
                    .navigationTitle("Adicionar")
                }
            }
        }
    }

    // MARK: - Aba 0: Variação A · Foco Total / Descanso Automático

    @ViewBuilder
    private var telaPrincipalSerieOuDescanso: some View {
        if workoutManager.descansoAtivo, let terminaEm = workoutManager.descansoTerminaEm {
            VStack(spacing: 8) {
                Text("Descanso")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(timerInterval: Date()...max(Date(), terminaEm), countsDown: true)
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.orange)

                if let atual = itemAtual {
                    Text(atual.nome)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if !isLuminanceReduced {
                    HStack(spacing: 8) {
                        Button("+30s") {
                            workoutManager.adicionarTempoDescanso(30)
                        }
                        .buttonStyle(.bordered)

                        Button("Pular") {
                            workoutManager.pularDescanso()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .handGestureShortcut(.primaryAction)
                    }
                }
            }
            .padding(.horizontal, 4)
        } else if let atual = itemAtual {
            let validasFeitas = sessao.seriesValidas.filter { $0.exercicioID == atual.id }.count
            VStack(spacing: 6) {
                HStack {
                    Button {
                        tipoDraft = (tipoDraft == .valida) ? .aquecimento : .valida
                    } label: {
                        Text(tipoDraft.rawValue.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tipoDraft == .valida ? Color.blue.opacity(0.25) : Color.orange.opacity(0.25))
                            .foregroundStyle(tipoDraft == .valida ? .blue : .orange)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text("Série \(validasFeitas + 1)/\(atual.seriesAlvo)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Text(atual.nome)
                    .font(.headline)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 2)

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(Int(cargaDraft))")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(focoCoroa == .carga ? .green : .primary)
                        .overlay(alignment: .bottom) {
                            if focoCoroa == .carga {
                                Rectangle().fill(.green).frame(height: 2)
                            }
                        }
                        .onTapGesture {
                            focoCoroa = .carga
                            coroaValor = cargaDraft
                        }
                        .accessibilityLabel("Carga \(Int(cargaDraft)) quilos")

                    Text("kg ×")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    Text("\(repsDraft)")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(focoCoroa == .reps ? .green : .primary)
                        .overlay(alignment: .bottom) {
                            if focoCoroa == .reps {
                                Rectangle().fill(.green).frame(height: 2)
                            }
                        }
                        .onTapGesture {
                            focoCoroa = .reps
                            coroaValor = Double(repsDraft)
                        }
                        .accessibilityLabel("\(repsDraft) repetições")
                }
                .focusable()
                .digitalCrownRotation(
                    $coroaValor,
                    from: 0,
                    through: focoCoroa == .carga ? 400 : 100,
                    by: 1,
                    sensitivity: .medium,
                    isContinuous: false,
                    isHapticFeedbackEnabled: true
                )
                .onChange(of: coroaValor) { _, novo in
                    if focoCoroa == .carga {
                        cargaDraft = max(0, novo.rounded())
                    } else {
                        repsDraft = max(1, Int(novo.rounded()))
                    }
                }

                Text("Alvo: \(atual.faixaReps) reps")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 2)

                if !isLuminanceReduced {
                    Button {
                        confirmarSerie(exercicio: atual)
                    } label: {
                        Label("Confirmar", systemImage: "checkmark")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .handGestureShortcut(.primaryAction)
                }
            }
            .padding(.horizontal, 4)
        } else {
            VStack(spacing: 10) {
                Text("Sem exercícios")
                    .font(.headline)
                Button("Adicionar Exercício") {
                    mostrandoCatalogo = true
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // MARK: - Aba 1: Lista de Exercícios (trocar ordem / adicionar avulso)

    private var listaExerciciosView: some View {
        List {
            ForEach(Array(itens.enumerated()), id: \.element.id) { idx, item in
                let feitas = sessao.seriesValidas.filter { $0.exercicioID == item.id }.count
                Button {
                    workoutManager.cancelarDescanso()
                    indiceAtual = idx
                    carregarSugestaoParaAtual()
                    abaSelecionada = 0
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(item.nome)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Text("\(feitas)/\(item.seriesAlvo) séries")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if feitas >= item.seriesAlvo {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
            }

            Button {
                mostrandoCatalogo = true
            } label: {
                Label("Exercício Avulso", systemImage: "plus")
            }
        }
    }

    // MARK: - Aba 2: Controles da Sessão

    private var controlesSessaoView: some View {
        VStack(spacing: 12) {
            if workoutManager.frequenciaCardiaca > 0 {
                Label("\(Int(workoutManager.frequenciaCardiaca)) bpm", systemImage: "heart.fill")
                    .foregroundStyle(.red)
                    .font(.headline)
            }

            Text("\(sessao.seriesValidas.count) séries válidas")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button(role: .destructive) {
                encerrarSessao()
            } label: {
                Label("Encerrar Sessão", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
    }

    // MARK: - Resumo enxuto pós-Sessão

    private var resumoPosSessaoView: some View {
        VStack(spacing: 10) {
            Text("Sessão Concluída")
                .font(.caption.bold())
                .foregroundStyle(.green)

            Text("\(Int(sessao.duracaoSegundos / 60)) min · \(sessao.seriesValidas.count) séries")
                .font(.headline)

            Text("Salvo no HealthKit e pronto para sincronizar com o iPhone.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("Concluir") {
                onEncerrar()
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
        }
        .padding()
    }

    // MARK: - Lógica da Sessão

    private func carregarItensIniciais() {
        guard itens.isEmpty else { return }
        if let rotina {
            itens = rotina.prescricoesOrdenadas.map { p in
                ItemExercicio(
                    id: p.exercicioID,
                    nome: p.exercicioNomeSnapshot,
                    seriesAlvo: p.seriesAlvo,
                    faixaReps: p.faixaRepeticoesTexto,
                    repsMin: p.repeticoesMin,
                    descansoSegundos: p.descansoSegundos
                )
            }
        }
        carregarSugestaoParaAtual()
    }

    private func carregarSugestaoParaAtual() {
        guard let atual = itemAtual else { return }
        let seriesAtuais = sessao.seriesOrdenadas.map {
            SerieSnapshot(id: $0.id, exercicioID: $0.exercicioID, exercicioNome: $0.exercicioNomeSnapshot, cargaKg: $0.cargaKg, repeticoes: $0.repeticoes, tipo: $0.tipo, registradaEm: $0.registradaEm)
        }
        let historicoSnapshots = historicoSessoes
            .filter { $0.id != sessao.id }
            .map { s in
                SessaoSnapshot(
                    id: s.id,
                    rotinaID: s.rotinaID,
                    rotinaNome: s.rotinaNomeSnapshot,
                    iniciadaEm: s.iniciadaEm,
                    encerradaEm: s.encerradaEm,
                    series: s.seriesOrdenadas.map {
                        SerieSnapshot(id: $0.id, exercicioID: $0.exercicioID, exercicioNome: $0.exercicioNomeSnapshot, cargaKg: $0.cargaKg, repeticoes: $0.repeticoes, tipo: $0.tipo, registradaEm: $0.registradaEm)
                    }
                )
            }

        let sugestao = DomainRules.sugerirProximaSerie(
            exercicioID: atual.id,
            repeticoesAlvoMin: atual.repsMin,
            seriesNaSessaoAtual: seriesAtuais,
            sessoesAnteriores: historicoSnapshots
        )
        cargaDraft = sugestao.cargaKg ?? 0
        repsDraft = sugestao.repeticoes
        tipoDraft = sugestao.tipo
        coroaValor = (focoCoroa == .carga) ? cargaDraft : Double(repsDraft)
    }

    private func confirmarSerie(exercicio: ItemExercicio) {
        let nova = Serie(
            exercicioID: exercicio.id,
            exercicioNomeSnapshot: exercicio.nome,
            cargaKg: cargaDraft > 0 ? cargaDraft : nil,
            repeticoes: repsDraft,
            tipo: tipoDraft,
            registradaEm: Date(),
            sessao: sessao
        )
        modelContext.insert(nova)
        try? modelContext.save()
        workoutManager.tocarHaptico(.success)
        workoutManager.iniciarDescanso(segundos: exercicio.descansoSegundos)
    }

    private func avancarSeConcluiuExercicio() {
        guard let atual = itemAtual else { return }
        let validas = sessao.seriesValidas.filter { $0.exercicioID == atual.id }.count
        if validas >= atual.seriesAlvo {
            if let proximoIdx = itens.indices.first(where: { idx in
                idx > indiceAtual && sessao.seriesValidas.filter { $0.exercicioID == itens[idx].id }.count < itens[idx].seriesAlvo
            }) {
                indiceAtual = proximoIdx
            }
        }
        carregarSugestaoParaAtual()
    }

    private func adicionarExercicioAvulso(_ ex: Exercicio) {
        let novo = ItemExercicio(id: ex.id, nome: ex.nome, seriesAlvo: 3, faixaReps: "8–12", repsMin: 8, descansoSegundos: 90)
        itens.append(novo)
        indiceAtual = itens.count - 1
        carregarSugestaoParaAtual()
        abaSelecionada = 0
    }

    private func encerrarSessao() {
        sessao.encerradaEm = Date()
        try? modelContext.save()

        let snapshot = SessaoSnapshot(
            id: sessao.id,
            rotinaID: sessao.rotinaID,
            rotinaNome: sessao.rotinaNomeSnapshot,
            iniciadaEm: sessao.iniciadaEm,
            encerradaEm: sessao.encerradaEm,
            series: sessao.seriesOrdenadas.map {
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
        WatchSyncService.shared.enviarSessaoParaIPhone(snapshot)
        Task {
            await workoutManager.finalizarSessaoHealthKit(sessaoID: sessao.id)
        }
        mostrandoResumo = true
    }
}
