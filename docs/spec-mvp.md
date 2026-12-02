# Especificação do MVP — LiveGym

Especificação consolidada a partir do mapa [LiveGym MVP: Experiência de treino com baixo atrito no Apple Watch e iPhone](https://github.com/MarceloWis/LiveGym/issues/1).

## 1. Objetivo e Escopo

Permitir que o praticante de musculação chegue à academia e treine com **esforço mínimo de registro** (usando apenas o Apple Watch durante a **Sessão**, sem precisar tirar o iPhone do bolso) e tenha **clareza real sobre sua evolução** ao longo das semanas no iPhone.

- **Público inicial**: uso pessoal real (*dogfooding*).
- **Plataforma e stack**: ecossistema Apple nativo — **Swift / SwiftUI** para **iOS + watchOS**, com integração ao **HealthKit**.
- **Fora do MVP**: multi-usuário/contas/social/monetização; Android/outros wearables/Web; bi-set/super-set/drop-set; séries por duração/isometria; métricas avançadas (1RM estimado, tonelagem por grupo muscular, RPE/RIR); contagem automática por sensores (`CoreMotion`) e comandos de voz livres; importação automática de fichas por foto/PDF/texto.

---

## 2. Modelo de Domínio

Vocabulário canônico mantido em [GLOSSARY.md](../GLOSSARY.md):

- **Plano** → composto por uma ou mais **Rotinas**. Apenas **1 Plano ativo por vez** (Planos anteriores ficam arquivados preservando histórico).
- **Rotina** → lista ordenada de **Prescrições** (ex.: "Treino A — Peito e Tríceps"). O app sugere automaticamente a **próxima Rotina em rotação**.
- **Exercício** → entidade reutilizável de catálogo (nome + grupo muscular principal), preservando o histórico de evolução através de diferentes **Planos** e **Rotinas**. Catálogo seed inicial em português (~40–60 exercícios) + criação livre de customizados.
- **Prescrição** → **Exercício** + séries alvo + faixa de repetições (`min–max`, cobrindo número fixo quando `min == max`) + descanso alvo em segundos.
- **Sessão** → execução real e datada, snapshot independente da **Rotina** (reordenar, substituir, pular ou adicionar exercícios/séries na academia altera apenas a **Sessão** atual). Permite encerramento parcial a qualquer momento e suporte a **Sessão Livre** (vínculo com **Rotina** opcional).
- **Série** → classificada como `Aquecimento` ou `Válida`, medida em repetições + **Carga** opcional em `kg` (valor prático lido/montado no equipamento; nula para peso corporal).
- **Recorde Pessoal (PR)** → melhor **Série** `Válida` de um **Exercício**, superada por maior **Carga** ou mesma **Carga** com mais repetições.
- **Meta Semanal** → quantidade alvo de **Sessões** por semana para acompanhar consistência.

---

## 3. Experiência no Apple Watch (Durante o Treino)

Baseada na pesquisa [watchos-low-friction-capture.md](https://github.com/MarceloWis/LiveGym/blob/research/watchos-low-friction-capture/docs/research/watchos-low-friction-capture.md) e no protótipo validado **Variação A · Foco Total** ([prototype-watch-workout.html](https://github.com/MarceloWis/LiveGym/blob/prototype/watch-workout-flow/prototype-watch-workout.html)):

1. **Início em 1 toque**: tela inicial exibe a próxima **Rotina** sugerida em rotação (1 toque para iniciar) + opção de **Sessão Livre** ou escolher outra **Rotina**.
2. **Série ativa (Variação A · Foco Total)**:
   - Topo: badge clicável `Válida` / `Aquecimento` + contador `Série X/Y` + nome do **Exercício**.
   - Centro: métrica grande `Carga kg × reps` **pré-preenchida** com a última execução daquele **Exercício** (ou alvo da **Prescrição** na primeira vez).
   - Rodapé: botão primário grande de **Confirmar Série**, também acionável por **Double Tap** (`.handGestureShortcut(.primaryAction)`).
3. **Ajuste via Digital Crown**: tocar em `Carga` ou `reps` foca o campo para ajuste direto na **Digital Crown** (incremento de `1 kg` / `1 rep`, com feedback háptico), sem teclado numérico.
4. **Descanso automático**: ao confirmar uma **Série**, o timer de descanso inicia automaticamente com o descanso alvo da **Prescrição**, visível em **Always-On Display** (via `HKWorkoutSession`), com **aviso háptico** ao terminar e ações rápidas de `+30s` ou `Pular`. Ao concluir as séries válidas alvo, avança automaticamente para o próximo **Exercício**.
5. **Flexibilidade no pulso**: lista de **Exercícios** da **Sessão** para navegar fora de ordem (quando um aparelho estiver ocupado), adicionar/pular **Séries** e adicionar **Exercício** avulso do catálogo. Encerramento parcial disponível a qualquer momento, exibindo resumo enxuto pós-**Sessão**.

---

## 4. Experiência no iPhone (Planejamento e Evolução)

Baseada nas decisões de [Planos e Rotinas](https://github.com/MarceloWis/LiveGym/issues/8) e no protótipo validado **Variação C · Por Rotina** ([prototype-iphone-progress.html](https://github.com/MarceloWis/LiveGym/blob/prototype/iphone-progress-ui/prototype-iphone-progress.html)):

1. **Gestão de Planos e Rotinas**:
   - Criação e edição manual rápida de **Planos**, **Rotinas** e **Prescrições** com defaults inteligentes (`3×8–12`, descanso `90s`).
   - Busca rápida no catálogo seed de **Exercícios** em português e criação inline de **Exercícios** customizados.
   - Seleção de **1 Plano ativo** (demais arquivados sem perder histórico).
2. **Painel de Evolução (Variação C · Por Rotina)**:
   - Card compacto de **Consistência** no topo (**Meta Semanal** configurável de **Sessões**, ex.: `3/4`).
   - Evolução agrupada pelas **Rotinas** do **Plano** ativo (`Treino A / B / C`), listando cada **Exercício** com sua melhor **Série** `Válida` e indicador imediato (`🏆 PR`, `↑`, `=`).
   - Ao tocar em um **Exercício**, exibe a curva simples da melhor **Série** `Válida` por **Sessão** ao longo do tempo.
3. **Resumo pós-Sessão**:
   - Duração, total de **Séries** `Válidas`, destaque de **Recorde Pessoal (PR)** (se houver), comparativo direto com a última execução daquela **Rotina** e progresso atualizado na **Meta Semanal**.

---

## 5. Arquitetura de Dados, Sync e HealthKit

Detalhada em [ADR-0001](./adr/0001-offline-first-swiftdata-cloudkit-healthkit.md) e na pesquisa [ios-watchos-healthkit-sync.md](https://github.com/MarceloWis/LiveGym/blob/research/ios-watchos-healthkit-sync/docs/research/ios-watchos-healthkit-sync.md):

- **Persistência**: `SwiftData` + `CloudKit` (iCloud privado), sem backend próprio; schema compatível com restrições do `CloudKit` (relacionamentos opcionais, sem `@Attribute(.unique)`).
- **Sync local offline**: `WatchConnectivity` (`updateApplicationContext` iPhone → Watch para **Plano** ativo/catálogo; `transferUserInfo` Watch → iPhone para **Sessões** concluídas sem internet).
- **Identidade e conflitos**: UUID estável em todas as entidades; **Sessões** idempotentes/deduplicadas por UUID na camada de aplicação; *last-write-wins* para **Planos** e **Rotinas**.
- **HealthKit**: `HKWorkoutSession` (`.traditionalStrengthTraining`) + `HKLiveWorkoutBuilder` autônomos no Watch com `recoverActiveWorkoutSession`, gravando o UUID da **Sessão** em `HKMetadataKeyExternalUUID`.
