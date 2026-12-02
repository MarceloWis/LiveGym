# Capacidades e Limites do watchOS para Captura de Treino com Baixo Atrito

> Pesquisa técnica para o [Issue #2](https://github.com/MarceloWis/LiveGym/issues/2) (LiveGym).  
> Escopo: o que é tecnicamente viável e confiável hoje no watchOS (Swift/SwiftUI, `HKWorkoutSession`, `CoreMotion`, Double Tap / gestos, Digital Crown, voz/ditado/Siri, Always-On Display e hápticos) para reduzir o atrito durante a musculação, e quais são as limitações reais de bateria, permissões, precisão e execução em segundo plano.

---

## Resumo Executivo

Para musculação no Apple Watch, **o fluxo de menor atrito e maior confiabilidade hoje combina**:

1. **`HKWorkoutSession` + `HKLiveWorkoutBuilder`** (obrigatório como espinha dorsal): mantém o app vivo em segundo plano, libera atualização de 1 Hz no Always-On Display, permite hápticos em segundo plano e habilita sensores de alta frequência.
2. **Confirmação por 1 toque + Double Tap (`.handGestureShortcut(.primaryAction)`)**: extremamente confiável para confirmar série concluída / iniciar descanso sem usar a outra mão (em Apple Watch Series 9 / Ultra 2+, watchOS 11+).
3. **Digital Crown (`.digitalCrownRotation`) com detents hápticos**: melhor mecanismo nativo para ajustar carga (kg) e repetições rapidamente com o dedo suado, sem teclado.
4. **Always-On Display (`TimelineView` + `isLuminanceReduced`) + Hápticos (`WKInterfaceDevice.current().play(_:)`)**: exibe timer de descanso e próxima série a 1 atualização/segundo com o pulso abaixado e avisa o fim do descanso pelo pulso.
5. **Contagem automática de repetições via `CoreMotion` (`CMMotionManager` / `CMBatchedSensorManager`)**: **viável apenas como auxílio/sugestão em exercícios de membros superiores com movimento cíclico do pulso**, mas **não confiável como fonte única de verdade** para musculação geral (membros inferiores, máquinas guiadas, isometria e exercícios onde o pulso fica parado).
6. **Voz / Ditado / Siri**: **útil para gatilhos de macro-ação via `AppIntents`** (ex.: iniciar/pausar treino via Siri ou Botão de Ação), mas **limitado para entrada contínua em tempo real dentro do app**, pois `SFSpeechRecognizer` não é suportado nativamente no watchOS e o ditado de sistema (`TextField`) exige interação modal e depende de rede/latência.

---

## 1. Execução em Segundo Plano e Ciclo de Vida (`HKWorkoutSession`)

### O que é viável
- Configurar `WKBackgroundModes` com `workout-processing` no `Info.plist` e iniciar uma `HKWorkoutSession` (ex.: `HKWorkoutActivityType.traditionalStrengthTraining`) mantém o app ativo em segundo plano mesmo quando o usuário abaixa o pulso ou sai do app.
- O watchOS automaticamente retorna o app de treino ao primeiro plano quando o usuário levanta o pulso (*frontmost app state*).
- `HKLiveWorkoutBuilder` coleta automaticamente frequência cardíaca e energia ativa durante a sessão.

### Limites reais
- Sem `HKWorkoutSession` ativa, o watchOS suspende o app rapidamente após o pulso abaixar; `WKExtendedRuntimeSession` não oferece o mesmo nível de prioridade, permanência de sensores ou retorno automático à tela.
- Apenas **uma** `HKWorkoutSession` pode rodar por vez no dispositivo; iniciar outro app de treino encerra a sessão atual.
- **Permissões obrigatórias**: `NSHealthShareUsageDescription` e `NSHealthUpdateUsageDescription` no `Info.plist`, além de solicitação explícita via `HKHealthStore.requestAuthorization(toShare:read:)`.

**Fontes primárias:**
- [Running workout sessions — Apple Developer Documentation](https://developer.apple.com/documentation/healthkit/workouts_and_activity_rings/running_workout_sessions)
- [HKWorkoutSession — Apple Developer Documentation](https://developer.apple.com/documentation/healthkit/hkworkoutsession)

---

## 2. Double Tap e Gestos (`.handGestureShortcut`)

### O que é viável
- Introduzido no **watchOS 11**, o modificador SwiftUI `.handGestureShortcut(.primaryAction)` permite associar o gesto nativo de **Double Tap** (pinça dupla entre indicador e polegar) diretamente a um `Button` ou `Toggle` da tela ativa.
- Ideal para a ação primária da musculação: **"Concluir série"** ou **"Iniciar próxima série"** com uma única mão (mesmo segurando halter ou garrafa com a outra).
- A resolução do alvo ocorre automaticamente por varredura (*leading-to-trailing*) na cena ativa.

### Limites reais
- **Restrição de hardware**: funciona apenas em **Apple Watch Series 9, Apple Watch Ultra 2 e modelos posteriores** rodando watchOS 11+.
- **Apenas uma ação primária** por tela (`.primaryAction`); não é possível mapear múltiplos gestos customizados de dedos via API pública.
- **Exige tela ativa/frente**: o gesto atua na cena em primeiro plano (pulso levantado).
- **Falsos positivos/negativos** durante a execução da série (mão fechada na barra/halter impede o gesto; soltar a barra e fazer o gesto após a série é o padrão confiável).

**Fontes primárias:**
- [handGestureShortcut(_:isEnabled:) — Apple Developer Documentation](https://developer.apple.com/documentation/swiftui/view/handgestureshortcut(_:isenabled:))
- [HandGestureShortcut.primaryAction — Apple Developer Documentation](https://developer.apple.com/documentation/swiftui/handgestureshortcut/primaryaction)

---

## 3. Ajuste Rápido sem Teclado (Digital Crown)

### O que é viável
- O modificador SwiftUI `.digitalCrownRotation(_:from:through:by:sensitivity:isContinuous:isHapticFeedbackEnabled:)` (combinado com `.focusable()`) permite girar a coroa para ajustar carga (ex.: incrementos de `2.5 kg` ou `1 kg`) ou número de repetições (`by: 1`) com feedback tátil de detent (`isHapticFeedbackEnabled: true`).
- Funciona de forma confiável com mãos suadas, luvas ou straps, onde tocar em botões pequenos ou teclados falha.

### Limites reais
- Exige que a view esteja focada (`.focusable()`), o que requer cuidado de UX ao alternar entre ajustar peso, repetições e rolar a lista de exercícios.

**Fontes primárias:**
- [digitalCrownRotation(_:from:through:by:sensitivity:isContinuous:isHapticFeedbackEnabled:) — Apple Developer Documentation](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(_:from:through:by:sensitivity:iscontinuous:ishapticfeedbackenabled:))

---

## 4. Contagem Automática de Repetições (`CoreMotion`)

### O que é viável
- **`CMMotionManager`**: entrega dados em tempo real (acelerômetro, giroscópio, `CMDeviceMotion`) em taxas moderadas (até ~100 Hz), útil para detecção contínua de padrões simples.
- **`CMBatchedSensorManager`** (watchOS 10+): entrega dados de **alta frequência em lotes** (tipicamente 1 lote/segundo) para economizar CPU/bateria:
  - Acelerômetro: até **800 Hz**
  - `DeviceMotion` / Giroscópio: até **200 Hz**
  - API moderna com Swift Concurrency (`accelerometerUpdates()`, `deviceMotionUpdates()`).
  - **Pré-requisito**: exige uma `HKWorkoutSession` ativa e hardware compatível (Apple Watch Series 8, Ultra e posteriores).

### Limites reais (precisão, bateria e física)
- **Limitação física do sensor no pulso**: o Apple Watch só mede movimento do **pulso**.
  - **Funciona razoavelmente bem** (com modelo Core ML ou filtro de sinal dedicado) em movimentos livres e cíclicos de membros superiores (rosca direta, desenvolvimento, supino com barra/halter, remada).
  - **Falha ou é altamente impreciso** em: exercícios de membros inferiores (leg press, cadeira extensora/flexora, panturrilha, agachamento onde as mãos ficam fixas na barra), exercícios isométricos (prancha) e máquinas onde o braço pouco se move.
- **Bateria e processamento**: manter `CMMotionManager` em alta taxa contínua + inferência Core ML drena bateria perceptivelmente em treinos de 60–90 min; `CMBatchedSensorManager` reduz acordadas de CPU, mas adiciona latência de ~1s (aceitável para contagem, não para feedback instantâneo sub-segundo).
- **Permissão**: exige `NSMotionUsageDescription` no `Info.plist`.

**Conclusão prática**: tratar contagem automática como **pré-preenchimento/sugestão opcional** para exercícios compatíveis, nunca como substituto do fluxo de confirmação em 1 toque/Double Tap.

**Fontes primárias:**
- [CMBatchedSensorManager — Apple Developer Documentation](https://developer.apple.com/documentation/coremotion/cmbatchedsensormanager)
- [CMMotionManager — Apple Developer Documentation](https://developer.apple.com/documentation/coremotion/cmmotionmanager)

---

## 5. Voz, Ditado e Siri (`AppIntents` vs. `Speech`)

### O que é viável
- **`AppIntents` (`StartWorkoutIntent`, intents customizados)**: suportado desde o watchOS 9+. Permite iniciar/pausar treinos via **Siri** e mapear o app ao **Botão de Ação** (Apple Watch Ultra). Também permite comandos curtos via Siri/Atalhos (ex.: registrar uma série via App Intent customizado).
- **Ditado nativo de sistema**: ao focar um `TextField` no SwiftUI (watchOS), o sistema oferece ditado/scribble/teclado nativo.

### Limites reais
- **`SFSpeechRecognizer` (framework `Speech`) NÃO está disponível nativamente no watchOS** para transcrição contínua em tempo real a partir de `AVAudioEngine`.
- Transcrição customizada exigiria gravar áudio no relógio e enviar ao iPhone via `WatchConnectivity` — o que introduz latência alta, depende de o iPhone estar próximo/acessível e consome bateria.
- **Ambiente de academia**: música alta, ruído de anilhas e ofegação degradam drasticamente o reconhecimento de voz; além disso, falar com o relógio a cada série gera atrito social.

**Conclusão prática**: usar `AppIntents` (`StartWorkoutIntent` + Botão de Ação) para iniciar/pausar o treino com zero atrito, mas **não depender de voz** como mecanismo principal de registro de séries.

**Fontes primárias:**
- [StartWorkoutIntent — Apple Developer Documentation](https://developer.apple.com/documentation/appintents/startworkoutintent)
- [App Intents — Apple Developer Documentation](https://developer.apple.com/documentation/appintents)

---

## 6. Always-On Display (`TimelineView` e `isLuminanceReduced`)

### O que é viável
- Durante uma `HKWorkoutSession` ativa, quando o usuário abaixa o pulso, o app entra em modo **Always On** (`@Environment(\.isLuminanceReduced) == true`).
- Diferente de apps comuns (limitados a atualizações por minuto), apps com sessão de treino ativa recebem cadência **`TimelineView.Context.Cadence.seconds` (~1 atualização por segundo)**.
- Isso permite exibir o **cronômetro de descanso**, o exercício atual e a carga/meta da próxima série de forma legível apenas olhando de relance, sem precisar levantar o pulso.

### Limites reais
- O sistema reduz o brilho e **limita animações e atualizações sub-segundo**; é obrigatório checar `isLuminanceReduced` e `context.cadence` para ocultar milissegundos, gráficos complexos e controles sensíveis a toques acidentais.
- Manter elementos com alto preenchimento de pixels claros em Always On aumenta o consumo de bateria da tela OLED.

**Fontes primárias:**
- [Designing your app for the Always On state — Apple Developer Documentation](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state)
- [isLuminanceReduced — Apple Developer Documentation](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced)
- [TimelineView — Apple Developer Documentation](https://developer.apple.com/documentation/swiftui/timelineview)

---

## 7. Hápticos (`WKInterfaceDevice` / `WKHapticType`)

### O que é viável
- `WKInterfaceDevice.current().play(_:)` oferece padrões nativos (`.start`, `.stop`, `.success`, `.notification`, `.directionUp`, `.directionDown`, `.click`).
- **Exceção crítica para treinos**: por padrão, `play(_:)` é ignorado em segundo plano (`WKApplicationState.background` / `.inactive`), **exceto quando há uma `HKWorkoutSession` ativa**. Isso permite alertar o fim do descanso diretamente no pulso mesmo com a tela escurecida.

### Limites reais
- **Interrupção de leitura cardíaca**: segundo a documentação da Apple, acionar o motor háptico interrompe temporariamente a coleta de frequência cardíaca pelo HealthKit — evite disparos frequentes.
- **Throttling**: chamadas em sequência rápida cortam o háptico anterior e sofrem atraso mínimo de ~100 ms.
- **Bateria**: uso excessivo de hápticos impacta perceptivelmente a autonomia do relógio.

**Fontes primárias:**
- [play(_:) — WKInterfaceDevice — Apple Developer Documentation](https://developer.apple.com/documentation/watchkit/wkinterfacedevice/play(_:))
- [WKHapticType — Apple Developer Documentation](https://developer.apple.com/documentation/watchkit/wkhaptictype)

---

## Matriz Resumo para Decisão no LiveGym

| Capacidade | Confiabilidade na Musculação | Requisitos / Limites | Recomendação LiveGym |
| :--- | :--- | :--- | :--- |
| **`HKWorkoutSession` + `HKLiveWorkoutBuilder`** | Alta | Permissões HealthKit; 1 sessão por vez | **Obrigatório (core)** |
| **1 Toque + Double Tap (`.handGestureShortcut`)** | Alta | Series 9 / Ultra 2+, watchOS 11+ | **Fluxo principal** de concluir série / iniciar descanso |
| **Digital Crown (`.digitalCrownRotation`)** | Alta | View `.focusable()` | **Fluxo principal** de ajuste de carga e reps |
| **Always-On (`TimelineView` + `isLuminanceReduced`)** | Alta | Cadência 1 Hz em treino; simplificar UI | **Obrigatório** para timer de descanso e próxima série |
| **Hápticos (`WKInterfaceDevice.play`)** | Alta | Funciona em background só com `HKWorkoutSession`; pausa leitura de FC | **Usar com parcimônia** (fim do descanso, confirmação) |
| **Voz / Siri (`AppIntents`)** | Média (macro) / Baixa (micro) | Sem `SFSpeechRecognizer` nativo; ruído de academia | **Opcional** para `StartWorkoutIntent` / Botão de Ação |
| **Contagem automática (`CoreMotion` / `CMBatchedSensorManager`)** | Baixa a Média (depende do exercício) | Exige `HKWorkoutSession`; falha em pernas/máquinas/isometria | **Fase futura / experimental**, sempre com confirmação manual |
