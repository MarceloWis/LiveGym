# ADR-0001: Arquitetura offline-first com SwiftData, CloudKit, WatchConnectivity e HealthKit

- **Status**: Aceito
- **Data**: 2026-12-02

## Contexto

O LiveGym é um app nativo iOS + watchOS para uso pessoal real na academia, onde o Apple Watch conduz a **Sessão** de forma autônoma (sem depender do iPhone por perto ou de conexão com a internet), enquanto o iPhone é usado para gerenciar **Planos**, **Rotinas** e acompanhar a evolução. Além disso, cada **Sessão** precisa integrar-se ao Apple Health / Fitness (anéis de exercício, calorias e frequência cardíaca).

## Decisão

1. **Fonte de verdade sem backend próprio**: usar **`SwiftData` + `CloudKit` (banco privado do iCloud)** para persistir `Plano`, `Rotina`, `Exercício`, `Prescrição`, `Sessão` e `Série` em ambos os dispositivos.
2. **Sincronização local offline via `WatchConnectivity`**:
   - `updateApplicationContext` do iPhone → Watch para manter o **Plano** ativo, **Rotinas** e catálogo de **Exercícios** sempre disponíveis offline no pulso.
   - `transferUserInfo` do Watch → iPhone para entregar **Sessões** concluídas imediatamente via Bluetooth/Wi-Fi local, mesmo sem internet/iCloud.
3. **Identidade e resolução de conflitos**:
   - Todas as entidades carregam um **UUID estável** gerado na criação.
   - **Sessões** são *append-only* e idempotentes/deduplicadas por UUID (evitando duplicação quando chegam via `WatchConnectivity` e depois via `CloudKit`).
   - **Planos** e **Rotinas** usam *last-write-wins* (edições estruturais ocorrem apenas no iPhone).
4. **HealthKit e resiliência no Watch**:
   - Cada **Sessão** ativa no Watch executa `HKWorkoutSession` (`.traditionalStrengthTraining`) + `HKLiveWorkoutBuilder` com `recoverActiveWorkoutSession` para sobreviver a reinícios inesperados.
   - O UUID da **Sessão** é gravado em `HKMetadataKeyExternalUUID` ao finalizar o treino no HealthKit, mantendo **Séries** e **Cargas** no `SwiftData` e anéis/FC/calorias no HealthKit.

## Consequências

- **Positivas**: zero infraestrutura de servidor/auth no MVP; funcionamento 100% offline na academia; backup automático na conta iCloud pessoal; integração nativa com Apple Fitness.
- **Trade-offs**: exige compatibilidade estrita do schema `SwiftData` com as restrições do `CloudKit` (relacionamentos opcionais, sem `@Attribute(.unique)` — deduplicação garantida na camada de aplicação por UUID); eventual migração para multi-usuário/Android no futuro exigirá uma camada de sync própria.
