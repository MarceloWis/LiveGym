# LiveGym

Acompanhamento de treinos de musculação para uso pessoal no ecossistema Apple (Apple Watch durante o treino, iPhone para planejamento e evolução).

## Language

**Plano**:
Um programa completo de musculação composto por uma ou mais **Rotinas** (ex.: "Hipertrofia ABC").
_Avoid_: Ficha, programa, treino

**Rotina**:
Um template ordenado de **Prescrições** que representa um dia específico de treino dentro de um **Plano** (ex.: "Treino A — Peito e Tríceps").
_Avoid_: Ficha do dia, treino planejado, template

**Exercício**:
Um movimento de musculação reutilizável no catálogo, identificado por nome e grupo muscular principal, que conecta o histórico de evolução através de diferentes **Planos** e **Rotinas**.
_Avoid_: Aparelho, movimento, atividade

**Prescrição**:
A configuração planejada de um **Exercício** dentro de uma **Rotina**, contendo quantidade de séries alvo, faixa de repetições (`min–max`) e tempo de descanso alvo em segundos.
_Avoid_: Item da ficha, meta do exercício

**Sessão**:
Uma execução real e datada de treino na academia, podendo ser iniciada a partir de uma **Rotina** (como snapshot independente) ou como **Sessão Livre**.
_Avoid_: Treino realizado, log, workout

**Sessão Livre**:
Uma **Sessão** iniciada sem vínculo com uma **Rotina** prévia, onde os **Exercícios** são adicionados livremente durante o treino.
_Avoid_: Treino avulso, treino livre

**Série**:
Uma execução individual de um **Exercício** dentro de uma **Sessão**, medida em repetições e **Carga** opcional, classificada como `Aquecimento` ou `Válida`.
_Avoid_: Set, repetição

**Carga**:
O peso em quilogramas (`kg`) registrado em uma **Série**, informado pelo valor prático lido ou montado no equipamento; opcional/nula em **Exercícios** de peso corporal.
_Avoid_: Peso total, tonelagem

**Recorde Pessoal (PR)**:
A melhor **Série** `Válida` já registrada para um **Exercício**, superada por maior **Carga** ou pela mesma **Carga** com mais repetições.
_Avoid_: 1RM, marca máxima, recorde

**Meta Semanal**:
A quantidade alvo de **Sessões** por semana configurada para acompanhar a consistência ao longo das semanas.
_Avoid_: Streak obrigatório, meta diária

**Detecção de Repetições**:
Contagem automática de repetições em tempo real no Apple Watch a partir dos sensores de movimento do punho durante uma **Série** ativa de um **Exercício** compatível.
_Avoid_: Contador automático, sensor de treino
