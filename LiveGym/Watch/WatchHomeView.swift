import SwiftUI
import SwiftData
import LiveGymCore

struct WatchHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(WorkoutSessionManager.self) private var workoutManager

    @Query(filter: #Predicate<Plano> { $0.ativo == true }) private var planosAtivos: [Plano]
    @Query(sort: \Sessao.iniciadaEm, order: .reverse) private var sessoes: [Sessao]

    @State private var sessaoAtiva: Sessao?
    @State private var rotinaSelecionada: Rotina?

    private var planoAtivo: Plano? { planosAtivos.first }

    private var proximaRotina: Rotina? {
        guard let plano = planoAtivo else { return nil }
        let ordenadas = plano.rotinasOrdenadas
        let snapshots = sessoes.map { s in
            SessaoSnapshot(id: s.id, rotinaID: s.rotinaID, rotinaNome: s.rotinaNomeSnapshot, iniciadaEm: s.iniciadaEm, encerradaEm: s.encerradaEm)
        }
        guard let nextID = DomainRules.proximaRotinaID(rotinasOrdenadasIDs: ordenadas.map(\.id), sessoes: snapshots) else {
            return ordenadas.first
        }
        return ordenadas.first { $0.id == nextID } ?? ordenadas.first
    }

    var body: some View {
        NavigationStack {
            if let sessao = sessaoAtiva {
                ActiveSessionWatchView(
                    sessao: sessao,
                    rotina: rotinaSelecionada,
                    onEncerrar: {
                        sessaoAtiva = nil
                        rotinaSelecionada = nil
                    }
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if let proxima = proximaRotina {
                            Text("PRÓXIMA ROTINA")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)

                            Text(proxima.nome)
                                .font(.headline)

                            Text("\(proxima.prescricoesOrdenadas.count) exercícios")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Button {
                                iniciar(rotina: proxima)
                            } label: {
                                Label("Iniciar", systemImage: "play.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                            .handGestureShortcut(.primaryAction)
                            .accessibilityLabel("Iniciar \(proxima.nome)")
                        } else {
                            Text("Nenhum Plano ativo")
                                .font(.headline)
                            Text("Crie seu Plano no iPhone ou comece uma Sessão Livre.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if let plano = planoAtivo, plano.rotinasOrdenadas.count > 1 {
                            Divider()
                            Text("OUTRAS ROTINAS")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            ForEach(plano.rotinasOrdenadas.filter { $0.id != proximaRotina?.id }) { rotina in
                                Button(rotina.nome) {
                                    iniciar(rotina: rotina)
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        Button {
                            iniciar(rotina: nil)
                        } label: {
                            Label("Sessão Livre", systemImage: "plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 4)
                }
                .navigationTitle("LiveGym")
            }
        }
    }

    private func iniciar(rotina: Rotina?) {
        let nova = Sessao(
            rotinaID: rotina?.id,
            rotinaNomeSnapshot: rotina?.nome ?? "Sessão Livre",
            iniciadaEm: Date()
        )
        modelContext.insert(nova)
        try? modelContext.save()
        rotinaSelecionada = rotina
        sessaoAtiva = nova
        Task {
            await workoutManager.iniciarSessaoHealthKit()
        }
    }
}
