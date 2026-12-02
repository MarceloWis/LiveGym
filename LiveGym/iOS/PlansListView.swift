import SwiftUI
import SwiftData
import LiveGymCore

struct PlansListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plano.atualizadoEm, order: .reverse) private var planos: [Plano]
    @Query(sort: \Exercicio.nome) private var exercicios: [Exercicio]
    @AppStorage("livegym_meta_semanal") private var metaSemanal: Int = 4

    @State private var mostrandoNovoPlano = false
    @State private var nomeNovoPlano = ""

    private var planoAtivo: Plano? { planos.first { $0.ativo } }
    private var planosArquivados: [Plano] { planos.filter { !$0.ativo } }

    var body: some View {
        NavigationStack {
            List {
                if let ativo = planoAtivo {
                    Section("Plano Ativo") {
                        NavigationLink {
                            PlanDetailView(plano: ativo, onSync: sincronizarComWatch)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ativo.nome)
                                    .font(.headline)
                                Text("\(ativo.rotinasOrdenadas.count) rotinas")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    Section {
                        ContentUnavailableView(
                            "Nenhum Plano ativo",
                            systemImage: "dumbbell",
                            description: Text("Crie seu Plano de musculação para sincronizar com o Apple Watch.")
                        )
                    }
                }

                if !planosArquivados.isEmpty {
                    Section("Planos Arquivados") {
                        ForEach(planosArquivados) { plano in
                            NavigationLink {
                                PlanDetailView(plano: plano, onSync: sincronizarComWatch)
                            } label: {
                                HStack {
                                    Text(plano.nome)
                                    Spacer()
                                    Button("Ativar") {
                                        ativarPlano(plano)
                                    }
                                    .buttonStyle(.bordered)
                                    .font(.caption)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Planos")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        mostrandoNovoPlano = true
                    } label: {
                        Label("Novo Plano", systemImage: "plus")
                    }
                }
            }
            .alert("Novo Plano", isPresented: $mostrandoNovoPlano) {
                TextField("Ex.: Hipertrofia ABC", text: $nomeNovoPlano)
                Button("Criar") {
                    criarPlano()
                }
                Button("Cancelar", role: .cancel) {
                    nomeNovoPlano = ""
                }
            }
        }
    }

    private func criarPlano() {
        let nome = nomeNovoPlano.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nome.isEmpty else { return }
        for p in planos { p.ativo = false }
        let novo = Plano(nome: nome, ativo: true, atualizadoEm: Date())
        modelContext.insert(novo)
        try? modelContext.save()
        nomeNovoPlano = ""
        sincronizarComWatch()
    }

    private func ativarPlano(_ plano: Plano) {
        for p in planos { p.ativo = (p.id == plano.id) }
        plano.atualizadoEm = Date()
        try? modelContext.save()
        sincronizarComWatch()
    }

    private func sincronizarComWatch() {
        let ativoPayload = planoAtivo.map { p in
            PlanoSyncPayload(
                id: p.id,
                nome: p.nome,
                atualizadoEm: p.atualizadoEm,
                rotinas: p.rotinasOrdenadas.map { r in
                    RotinaSyncPayload(
                        id: r.id,
                        nome: r.nome,
                        ordem: r.ordem,
                        prescricoes: r.prescricoesOrdenadas.map { pr in
                            PrescricaoSyncPayload(
                                id: pr.id,
                                ordem: pr.ordem,
                                exercicioID: pr.exercicioID,
                                exercicioNome: pr.exercicioNomeSnapshot,
                                seriesAlvo: pr.seriesAlvo,
                                repeticoesMin: pr.repeticoesMin,
                                repeticoesMax: pr.repeticoesMax,
                                descansoSegundos: pr.descansoSegundos
                            )
                        }
                    )
                }
            )
        }
        let exPayloads = exercicios.map {
            ExercicioSyncPayload(id: $0.id, nome: $0.nome, grupoMuscular: $0.grupoMuscular, customizado: $0.customizado)
        }
        WatchSyncService.shared.enviarContextoParaWatch(
            WatchContextPayload(planoAtivo: ativoPayload, exercicios: exPayloads, metaSemanal: metaSemanal)
        )
    }
}

struct PlanDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var plano: Plano
    let onSync: () -> Void

    @State private var mostrandoNovaRotina = false
    @State private var nomeNovaRotina = ""

    var body: some View {
        List {
            Section("Rotinas do Plano") {
                ForEach(plano.rotinasOrdenadas) { rotina in
                    NavigationLink {
                        RoutineDetailView(rotina: rotina, onSync: {
                            plano.atualizadoEm = Date()
                            try? modelContext.save()
                            onSync()
                        })
                    } label: {
                        VStack(alignment: .leading) {
                            Text(rotina.nome).font(.headline)
                            Text("\(rotina.prescricoesOrdenadas.count) exercícios")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let ordenadas = plano.rotinasOrdenadas
                    for idx in offsets { modelContext.delete(ordenadas[idx]) }
                    plano.atualizadoEm = Date()
                    try? modelContext.save()
                    onSync()
                }
            }
        }
        .navigationTitle(plano.nome)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    mostrandoNovaRotina = true
                } label: {
                    Label("Nova Rotina", systemImage: "plus")
                }
            }
        }
        .alert("Nova Rotina", isPresented: $mostrandoNovaRotina) {
            TextField("Ex.: Treino A — Peito e Tríceps", text: $nomeNovaRotina)
            Button("Adicionar") {
                let nome = nomeNovaRotina.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !nome.isEmpty else { return }
                let rotina = Rotina(nome: nome, ordem: plano.rotinasOrdenadas.count, plano: plano)
                modelContext.insert(rotina)
                plano.atualizadoEm = Date()
                try? modelContext.save()
                nomeNovaRotina = ""
                onSync()
            }
            Button("Cancelar", role: .cancel) { nomeNovaRotina = "" }
        }
    }
}

struct RoutineDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Exercicio.nome) private var catalogo: [Exercicio]

    @Bindable var rotina: Rotina
    let onSync: () -> Void

    @State private var mostrandoSeletor = false
    @State private var busca = ""
    @State private var novoExercicioNome = ""
    @State private var novoExercicioGrupo: GrupoMuscular = .peito

    private var catalogoFiltrado: [Exercicio] {
        guard !busca.isEmpty else { return catalogo }
        return catalogo.filter { $0.nome.localizedCaseInsensitiveContains(busca) }
    }

    var body: some View {
        List {
            ForEach(rotina.prescricoesOrdenadas) { presc in
                VStack(alignment: .leading, spacing: 4) {
                    Text(presc.exercicioNomeSnapshot)
                        .font(.headline)
                    Text("\(presc.seriesAlvo) séries · \(presc.faixaRepeticoesTexto) reps · \(presc.descansoSegundos)s descanso")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .onDelete { offsets in
                let ordenadas = rotina.prescricoesOrdenadas
                for idx in offsets { modelContext.delete(ordenadas[idx]) }
                try? modelContext.save()
                onSync()
            }
        }
        .navigationTitle(rotina.nome)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    mostrandoSeletor = true
                } label: {
                    Label("Adicionar Exercício", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $mostrandoSeletor) {
            NavigationStack {
                List {
                    Section("Criar Exercício Customizado") {
                        TextField("Nome do exercício", text: $novoExercicioNome)
                        Picker("Grupo muscular", selection: $novoExercicioGrupo) {
                            ForEach(GrupoMuscular.allCases) { grupo in
                                Text(grupo.rawValue).tag(grupo)
                            }
                        }
                        Button("Criar e Adicionar à Rotina") {
                            let nome = novoExercicioNome.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !nome.isEmpty else { return }
                            let ex = Exercicio(nome: nome, grupoMuscular: novoExercicioGrupo, customizado: true)
                            modelContext.insert(ex)
                            adicionarPrescricao(ex)
                            novoExercicioNome = ""
                            mostrandoSeletor = false
                        }
                    }

                    Section("Catálogo") {
                        ForEach(catalogoFiltrado) { ex in
                            Button {
                                adicionarPrescricao(ex)
                                mostrandoSeletor = false
                            } label: {
                                HStack {
                                    Text(ex.nome)
                                    Spacer()
                                    Text(ex.grupoMuscular.rawValue)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .searchable(text: $busca, prompt: "Buscar exercício")
                .navigationTitle("Adicionar Exercício")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fechar") { mostrandoSeletor = false }
                    }
                }
            }
        }
    }

    private func adicionarPrescricao(_ exercicio: Exercicio) {
        let presc = Prescricao(
            ordem: rotina.prescricoesOrdenadas.count,
            exercicioID: exercicio.id,
            exercicioNomeSnapshot: exercicio.nome,
            seriesAlvo: 3,
            repeticoesMin: 8,
            repeticoesMax: 12,
            descansoSegundos: 90,
            rotina: rotina
        )
        modelContext.insert(presc)
        try? modelContext.save()
        onSync()
    }
}
