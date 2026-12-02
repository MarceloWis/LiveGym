# Arquitetura de Sincronização e HealthKit entre iOS e watchOS (LiveGym)

> **Contexto:** Pesquisa para a issue [#3](https://github.com/MarceloWis/LiveGym/issues/3) — melhores práticas nativas Apple para um app iOS + watchOS de musculação onde o **Apple Watch conduz o treino de forma autônoma** (sem depender do iPhone por perto) e sincroniza depois com o iPhone.

---

## Resumo Executivo (Recomendação Arquitetural)

Para um app de musculação autônomo no Apple Watch com companion no iPhone, a arquitetura nativa Apple recomendada combina **três camadas complementares**, cada uma no papel para o qual foi projetada:

1. **Execução do Treino no Watch (`HealthKit`)**: Usar `HKWorkoutSession` (com `.traditionalStrengthTraining`) + `HKLiveWorkoutBuilder` rodando **localmente e de forma autônoma** no watchOS, com recuperação de crash via `HKHealthStore.recoverActiveWorkoutSession(completion:)`. O `HKWorkout` salvo no Watch sincroniza **automaticamente** com o HealthKit do iPhone pelo próprio sistema operacional.
2. **Persistência e Sincronização de Dados Ricos (`SwiftData` + `CloudKit` como fonte de verdade, com `WatchConnectivity` para entrega imediata/offline local)**:
   - **SwiftData + CloudKit** (`ModelConfiguration(cloudKitDatabase: .private(...))`) mantém rotinas, histórico de treinos, séries, cargas e repetições sincronizados entre Watch, iPhone e iCloud — funcionando mesmo quando o Watch está no Wi-Fi/Celular sem o iPhone por perto.
   - **WatchConnectivity** (`WCSession.transferUserInfo(_:)` e `updateApplicationContext(_:)`) atua como canal complementar de **baixa latência via Bluetooth** para: (a) empurrar o plano de treino mais recente do iPhone para o Watch antes do treino (`updateApplicationContext`), e (b) enviar o resumo/log do treino recém-finalizado assim que o Watch reconectar ao iPhone sem depender de internet (`transferUserInfo`).
3. **Metadados Ricos no HealthKit (Padrão Ponteiro + Intervalos)**:
   - O HealthKit **não suporta estruturas aninhadas** (arrays/dicionários de séries e repetições) no dicionário `metadata` — apenas `String`, `NSNumber`, `Date` e `HKQuantity`.
   - **Prática recomendada**: gravar um identificador único do treino do LiveGym em `HKMetadataKeyExternalUUID` (e opcionalmente `HKMetadataKeySyncIdentifier`) no `HKWorkout` para vincular 1:1 com o registro rico no `SwiftData`/`CloudKit`, e usar `HKWorkoutActivity` (watchOS 9+) ou `HKWorkoutEvent` para marcar intervalos/exercícios dentro do treino quando fizer sentido.

---

## 1. Treino Autônomo no Apple Watch: `HKWorkoutSession` + `HKLiveWorkoutBuilder`

### Por que o Watch deve ser o dono da sessão
No watchOS, uma `HKWorkoutSession` roda **fora do processo do app (out-of-process)** no nível do sistema. Isso garante:
- Execução contínua em background e coleta ininterrupta de sensores (frequência cardíaca, calorias ativas, movimento) mesmo com a tela apagada ou o pulso abaixado.
- Autonomia total sem o iPhone por perto (academia sem celular).
- Sobrevivência a crashes ou encerramento do app pelo sistema.

### Configuração para Musculação
```swift
let configuration = HKWorkoutConfiguration()
configuration.activityType = .traditionalStrengthTraining // Musculação (máquinas / pesos livres)
configuration.locationType = .indoor

let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
let builder = session.associatedWorkoutBuilder()
builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)

session.delegate = self
builder.delegate = self

let startDate = Date()
session.startActivity(with: startDate)
try await builder.beginCollection(at: startDate)
```

> **Nota sobre `activityType`:** A Apple diferencia `.traditionalStrengthTraining` (musculação tradicional com máquinas e pesos livres) de `.functionalStrengthTraining` (treino funcional). Para musculação clássica, `.traditionalStrengthTraining` é o tipo canônico.

### Recuperação de Crash / Interrupção (Obrigatório em Produção)
Se o app no Watch sofrer crash ou for encerrado durante o treino, a `HKWorkoutSession` **continua ativa no sistema**. Ao relançar o app, o watchOS invoca `handleActiveWorkoutRecovery()` no `WKApplicationDelegate`, onde o app deve recuperar a sessão e reconectar o `HKLiveWorkoutBuilder`:

```swift
func handleActiveWorkoutRecovery() {
    healthStore.recoverActiveWorkoutSession { [weak self] session, error in
        guard let session else { return }
        let builder = session.associatedWorkoutBuilder()
        // Reatribuir delegates e reconstruir estado da UI a partir de session.state + estado local persistido
        self?.reattach(session: session, builder: builder)
    }
}
```

**Boas práticas de resiliência no Watch:**
- Persistir cada série concluída imediatamente em disco local (SwiftData local) para que, em caso de crash, tanto a `HKWorkoutSession` quanto o progresso de séries/cargas sejam restaurados sem perda.
- Design de UI orientado ao estado real de `session.state` (`.running`, `.paused`, `.ended`).

### E o Mirroring (`startMirroringToCompanionDevice`, watchOS 10+)?
A partir do watchOS 10 / iOS 17, `HKWorkoutSession` suporta espelhamento em tempo real para o iPhone via `session.startMirroringToCompanionDevice()` (recebido no iOS via `HKHealthStore.workoutSessionMirroringStartHandler`).
- **Quando usar no LiveGym:** Como recurso **opcional** caso o usuário *esteja* com o iPhone por perto e queira ver o treino ao vivo na tela grande ou controlar timers de descanso pelo iPhone.
- **Quando NÃO depender dele:** Nunca como pré-requisito para o treino. A sessão deve sempre iniciar e encerrar localmente no Watch; se o mirroring falhar (iPhone fora de alcance), o treino continua normalmente.

---

## 2. Sincronização de Dados: `WatchConnectivity` vs. `CloudKit` / `SwiftData`

### Comparativo Técnico

| Critério | `WatchConnectivity` (`WCSession`) | `SwiftData` + `CloudKit` |
|---|---|---|
| **Dependência de Internet** | **Não** (usa Bluetooth / Wi-Fi local direto entre Watch e iPhone) | **Sim** (sincroniza via iCloud; Watch faz proxy pelo iPhone, Wi-Fi conhecido ou Celular) |
| **Autonomia sem iPhone** | Enfileira localmente e entrega apenas quando o iPhone reconectar | Sincroniza direto via Wi-Fi da academia ou Celular do Watch |
| **Backup e Multi-dispositivo** | Não (apenas par Watch ↔ iPhone) | Sim (iCloud privado do usuário, sobrevive a troca de aparelho) |
| **Modelo de Dados** | Dicionários Property List (`[String: Any]`) ou arquivos (`URL`) | Grafo de objetos `@Model` com persistência SQLite local offline-first |
| **Limites e Restrições Reais** | Ver tabela abaixo (tamanho de payload, simulador não suporta background) | Sem `@Attribute(.unique)`, todos os campos opcionais ou com valor default, relacionamentos opcionais |
| **Latência em Background** | Baixa quando pareados via Bluetooth; entregue em FIFO | Pode sofrer *throttling* agressivo no watchOS por economia de bateria |

### Detalhes e Limites Reais do `WatchConnectivity` (`WCSession`)
1. **`updateApplicationContext(_:)`**:
   - Mantém **apenas o estado mais recente** (sobrescreve contextos pendentes anteriores).
   - Ideal para: enviar do iPhone → Watch a lista atualizada de treinos/fichas ativas.
   - Limite: tipos Property List apenas; falha com `WCError.Code.payloadTooLarge` se exceder o limite interno do sistema.
2. **`transferUserInfo(_:)`**:
   - **Entrega garantida em background** em ordem FIFO, mesmo com o app suspenso.
   - Ideal para: enviar do Watch → iPhone cada treino finalizado (payload leve em JSON/dicionário) garantindo que nada se perca mesmo offline.
   - **Pegadinha importante:** **Não funciona no Simulador** (`transferUserInfo` e `transferFile` exigem dispositivos físicos pareados para teste).
3. **`transferFile(_:metadata:)`**:
   - Entrega garantida em background para payloads maiores (arquivos JSON/binários).
   - Também não funciona no Simulador; pode falhar com `WCError.Code.insufficientSpace` ou `WCError.Code.fileAccessDenied`.
4. **`sendMessage(_:replyHandler:errorHandler:)`**:
   - Apenas para comunicação imediata quando ambos os apps estão alcançáveis (`isReachable == true`). Não serve para fluxo autônomo/offline.

### Detalhes e Limites Reais do `SwiftData` + `CloudKit` no watchOS
- Suportado a partir do **watchOS 10.0+** via `ModelConfiguration(cloudKitDatabase: .automatic)` ou `.private("iCloud.com.livegym...")`.
- **Regras obrigatórias de schema CloudKit:**
  - Proibido usar `@Attribute(.unique)` (quebra o sync com CloudKit).
  - Todos os atributos do `@Model` precisam ser **opcionais** ou ter **valor padrão**.
  - Relacionamentos devem ser opcionais e com inverso explícito.
- **Capabilities obrigatórias no target watchOS:** `iCloud` (CloudKit) + `Background Modes` (`Remote notifications`).
- **Rede no watchOS:** o sistema tenta rotear CloudKit em 3 níveis: (1) proxy via iPhone pareado, (2) Wi-Fi conhecido, (3) Celular. Porém, hidratação inicial grande ou deltas em background sofrem *throttling* no Watch — por isso **não** se deve sincronizar histórico gigante inteiro para o Watch se puder evitar, ou deve-se manter o modelo leve.

### Estratégia Híbrida Recomendada para o LiveGym
- **Fonte de verdade persistente:** `SwiftData` + `CloudKit` (offline-first no Watch e no iPhone).
- **Acelerador local sem internet (`WatchConnectivity`):**
  - iPhone → Watch: `updateApplicationContext` com o snapshot leve das fichas de treino ativas (garante que, se o usuário editou a ficha no iPhone no vestiário sem sinal de internet, o Watch recebe via Bluetooth na hora).
  - Watch → iPhone: `transferUserInfo` com o `workoutUUID` e resumo/séries do treino finalizado (se o usuário abrir o iPhone logo após o treino sem internet na academia, o treino já aparece imediatamente, usando o mesmo `UUID` para deduplicar/mesclar quando o CloudKit sincronizar depois).

---

## 3. Salvando Metadados Ricos (Exercícios, Cargas, Séries, Repetições) no HealthKit

### A Limitação Fundamental do HealthKit
O método `HKWorkoutBuilder.addMetadata(_:)` aceita `[String: Any]`, mas o HealthKit **restringe estritamente os tipos de valor** permitidos no dicionário de metadados a:
- `String`
- `NSNumber` (incluindo `Bool`, `Int`, `Double`)
- `Date`
- `HKQuantity`

**Não é possível** armazenar arrays ou dicionários aninhados (ex: `[[exercicio: "Supino", series: [...]]]`) diretamente nos metadados do HealthKit. Embora tecnicamente fosse possível serializar um JSON em uma `String` customizada, isso é **antipadrão**: o HealthKit não foi projetado como banco de dados relacional/documental de treino, há limites práticos de tamanho/performance e outros apps/Apple Fitness não interpretam JSON proprietário.

### Padrão Recomendado pela Apple (Ponteiro + Metadados Padrão + `HKWorkoutActivity`)

1. **Chaves Padrão e Vínculo 1:1 com o Banco do App (`SwiftData`/`CloudKit`)**:
   Ao finalizar o `HKLiveWorkoutBuilder`, gravar os metadados padrão do HealthKit **mais** o identificador externo do treino no LiveGym:
   ```swift
   let metadata: [String: Any] = [
       HKMetadataKeyIndoorWorkout: true,
       HKMetadataKeyWorkoutBrandName: "LiveGym",
       HKMetadataKeyExternalUUID: workoutLog.id.uuidString,
       HKMetadataKeySyncIdentifier: workoutLog.id.uuidString,
       HKMetadataKeySyncVersion: 1
   ]
   try await builder.addMetadata(metadata)
   ```
   - `HKMetadataKeyExternalUUID` estabelece a âncora única entre o `HKWorkout` (que o watchOS sincroniza automaticamente para o HealthKit do iPhone) e o `WorkoutLog` rico (exercícios, séries, cargas, repetições, RPE, notas) armazenado no `SwiftData`/`CloudKit`.
   - Também previne duplicação: antes de importar ou regravar qualquer treino no HealthKit, o app consulta `HKWorkout` filtrando por `HKMetadataKeyExternalUUID`.

2. **Segmentação de Exercícios/Intervalos com `HKWorkoutActivity` (watchOS 9+ / iOS 16+)**:
   Se desejarmos enriquecer a linha do tempo do treino dentro do próprio HealthKit, `HKWorkoutBuilder` / `HKWorkoutSession` permite iniciar sub-atividades (`HKWorkoutActivity`) durante o treino com `startDate`, `endDate` e `metadata` próprios:
   ```swift
   session.beginNewActivity(configuration: exerciseConfig, date: Date(), metadata: [
       "LiveGymExerciseName": "Supino Reto",
       "LiveGymTotalVolumeKg": HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: 2400)
   ])
   ```
   - Útil para correlacionar **frequência cardíaca e gasto calórico por exercício** no pós-treino, já que `HKWorkoutActivity` calcula estatísticas (`statistics(for:)`) isoladas para aquele intervalo de tempo.
   - Os detalhes granulares de cada série (peso, reps, tipo de série, descanso) permanecem no `SwiftData`/`CloudKit`.

3. **Deduplicação e Sincronização Automática do HealthKit**:
   - **Nunca** salvar o mesmo treino duas vezes (uma no Watch e outra no iPhone).
   - Como o Watch conduziu o treino e chamou `builder.finishWorkout()`, o próprio sistema operacional sincroniza esse `HKWorkout` (e suas amostras de FC/calorias) para o HealthStore do iPhone. O app iOS apenas **lê** o `HKWorkout` correspondente via `HKMetadataKeyExternalUUID` para exibir métricas biométricas ao lado das séries/cargas do `SwiftData`.

---

## Referências (Documentação Oficial Apple)

- **HealthKit Workouts & Recovery:**
  - `HKWorkoutSession` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkworkoutsession`)
  - `HKLiveWorkoutBuilder` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkliveworkoutbuilder`)
  - `recoverActiveWorkoutSession(completion:)` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkhealthstore/recoveractiveworkoutsession(completion:)`)
  - `startMirroringToCompanionDevice(completion:)` & `workoutSessionMirroringStartHandler` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkworkoutsession/startmirroringtocompaniondevice(completion:)`)
  - `HKWorkoutActivityType.traditionalStrengthTraining` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkworkoutactivitytype/traditionalstrengthtraining`)
- **HealthKit Metadata & Activities:**
  - `HKWorkoutBuilder.addMetadata(_:completion:)` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkworkoutbuilder/addmetadata(_:completion:)`)
  - `HKWorkoutActivity` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkworkoutactivity`)
  - `HKMetadataKeyExternalUUID` & `HKMetadataKeySyncIdentifier` — Apple Developer Documentation (`developer.apple.com/documentation/healthkit/hkmetadatakeyexternaluuid`)
- **WatchConnectivity:**
  - `WCSession` (`updateApplicationContext`, `transferUserInfo`, `transferFile`) — Apple Developer Documentation (`developer.apple.com/documentation/watchconnectivity/wcsession`)
  - `WCError.Code` — Apple Developer Documentation (`developer.apple.com/documentation/watchconnectivity/wcerror/code`)
- **SwiftData + CloudKit:**
  - `ModelConfiguration` (`cloudKitDatabase`) — Apple Developer Documentation (`developer.apple.com/documentation/swiftdata/modelconfiguration`)
  - Syncing model data across a person's devices — Apple Developer Documentation (`developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices`)
