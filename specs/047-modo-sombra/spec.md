# Feature Specification: Modo sombra antes de activar las reglas nuevas del escáner

**Feature Branch**: `feature/HB-047-modo-sombra`

**Created**: 2026-12-06

**Status**: Done

**Input**: Segunda sub-entrega de la spec `047-embudo-alineado` del fork de Victor (commit `f82f221`): tras unificar
el motor de reglas en la sub-entrega anterior, activar el escáner nuevo de golpe es arriesgado porque cambia qué
vacantes se postulan sin forma de medir el efecto antes. Se agrega un periodo de "modo sombra": el radar sigue
postulando exactamente igual que antes, pero compara en silencio, oferta por oferta, lo que deciden las reglas
actuales contra las nuevas, y al cabo de unos días manda un resumen para decidir si activarlas.

## Alcance portado

- `Sources/HirebarDomain/ShadowMode.swift` (nuevo): `ShadowMode` (sombra/activo), `ShadowSide` (soloNuevas/
  soloActuales), `ShadowEntry`, `ShadowComparison`/`ShadowHit`/`RuleVerdictSummary`, y `ShadowState` (persistido en
  `sombra.json`) con `record(_:at:)`, `summaryDue(at:days:hour:)`, `perWeek`, `sample`, `activate()`, `restart(at:)`.
- `Sources/HirebarStorage/ShadowStore.swift` (nuevo): `FileShadowRepository` (load/save de `sombra.json`).
- `Sources/HirebarApplication/JobRadar.swift`: `refine` recibe un `ShadowMode`, pero el modo **no cambia qué se
  postula** — siempre decide con `JobRules.listing`/`JobRules.evaluate`, igual que la sub-entrega anterior, que ya
  está en producción en `develop`. El modo solo controla si se registra la comparación contra el bloqueo histórico
  de título/empresa (`hit.facts?.legacyBlock`, poblado por los 5 portales): en modo sombra se guarda en
  `ShadowState` cada oferta donde el bloqueo viejo y el motor nuevo discrepan; en modo activo no se registra nada.
  (La primera versión de esta sub-entrega sí usaba el modo para decidir qué postular, replicando el diseño de
  Victor — pero en su fork el modo sombra se activa ANTES de desplegar el motor nuevo, mientras que en este
  repositorio el motor ya está en producción desde el PR anterior; usar el bloqueo histórico como gate durante el
  periodo de sombra habría revertido el filtrado real. Corregido tras la revisión de código.) Se agregó también el
  conteo de descartes por regla (`descarte_E1`...`descarte_E10`) y de título bloqueado (`descarte_E5`) a las
  métricas, que antes no se registraban en ningún lado.
- `Sources/HirebarApplication/ControllerShadow.swift` (nuevo): resumen semanal (`sendShadowSummaryIfDue`,
  `shadowSummary`), botones "Activar"/"Seguir en sombra" (`chooseShadow`), y `recordAgentDiscards` — cuando el
  agente descarta una vacante ya aprobada por una razón que el escáner debió detectar él solo (cualquier regla
  fuera de A2/A3/A4, que sí exigen leer la conversación), se registra como "fallo del escáner"
  (`ScannerMiss`, en `metricas-claude.json`) para poder revisar esos casos luego.
- `Sources/HirebarApplication/Scheduler.swift`: dispara `sendShadowSummaryIfDue` cada corrida, con la misma hora
  configurable (`motor.json` → `programador.horaSombra`) que ya usan la limpieza dominical y el resumen diario.
- Comando `sombra` (verbo nuevo en `comandos.json`) para consultar el estado del modo sombra fuera del resumen
  automático.

## No portado (fuera de alcance de esta sub-entrega)

- La tercera sub-entrega de la 047 (dejar solo reglas de agente en las instrucciones y migrar el workspace).
- `ApplyYourselfList`/"Postula tú" del fork de Victor no se portó: este código ya tiene su propia implementación
  de esa lista, con un diseño distinto; `recordAgentDiscards` se adaptó para no depender de ella.

## Success Criteria

- `ShadowFlowTests.testUS5TheFirstRadarRunStartsTheShadowFileAndCountsDiscardsByRule`: la primera corrida del
  radar sin `sombra.json` crea el archivo en modo sombra y cuenta los descartes por regla en las métricas.
- `ShadowFlowTests.testSC006SevenDaysOfShadowEndWithTheTwentyTwentySummaryAndActivate`: tras el periodo
  configurado, se manda el resumen con el conteo de cada juego de reglas y las muestras de entran/salen, y
  "Activar" cambia el modo a activo.
- `ShadowFlowTests.testUS5KeepInShadowStartsAnotherPeriod`: "Seguir en sombra" reinicia el periodo sin activar.
- `ShadowFlowTests.testUS1AgentDiscardsOutsideA2A3A4AreRecordedAsScannerMisses`: un descarte del agente por una
  regla que no exige leer la conversación (p. ej. E3) se registra como fallo del escáner; uno que sí la exige
  (A2) no.
- `RadarTests` existentes (de la sub-entrega anterior) siguen en verde activando el modo explícitamente, ya que
  ahora validan el comportamiento en modo activo, no en modo sombra (su estado por defecto para una instalación
  nueva).
