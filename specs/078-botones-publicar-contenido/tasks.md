---

description: "Task list for feature implementation"
---

# Tasks: Botones de aprobación al publicar contenido

**Input**: Design documents from `specs/078-botones-publicar-contenido/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/telegram-commands.md,
quickstart.md

**Tests**: Incluidos (principio VII de la constitución).

**Organization**: Tareas agrupadas por historia de usuario, en el orden de prioridad del spec.

## Format: `[ID] [P?] [Story] Description`

## Phase 1: Setup

No aplica: no hay estructura nueva de proyecto que crear.

---

## Phase 2: Foundational (bloquea todas las historias)

**Purpose**: Infraestructura compartida que todas las historias necesitan: los dos verbos de botón
nuevos y el parámetro de destino en `askPerson`.

- [x] T001 [P] Agregar casos `publishApprove` y `publishSkip` a `CommandKind` en
  `Sources/HirebarApplication/CommandParser.swift`
- [x] T002 [P] Agregar los verbos `"publicasi"` → `publishApprove` y `"publicano"` → `publishSkip`
  en `Resources/comandos.json` (ver `contracts/telegram-commands.md`)
- [x] T003 Agregar el overload `askPerson(_:buttons:to: ChatDestination = .work)` en
  `Sources/HirebarApplication/Controller.swift` (mismo patrón que `reply(to:)`; usa
  `notifier(for: destination).chatId` y `.canUseTelegram`, igual que `askPerson(_:buttons:)` hoy
  pero paramétrico en destino); mantener la sobrecarga sin `to:` delegando a `to: .work` para no
  romper los llamados existentes (`AgentCommands.swift`, `ControllerShadow.swift`, `Scheduler.swift`)
- [x] T004 [P] Agregar helper `message(_:callback:from:)` en
  `Tests/HirebarUseCaseTests/EngineHarness.swift` que construya un `ChatMessage` con
  `callbackId` no nulo y el texto `"<verbo>:<argumento>"`, para simular un tap de botón en los
  tests (mismo patrón que `message(_:from:audio:)`, pero con callback)

**Checkpoint**: compila; ningún test existente se rompe; los verbos nuevos existen pero nada los
usa todavía.

---

## Phase 3: User Story 1 - Aprobar la publicación con un botón (Priority: P1) 🎯 MVP

**Goal**: Con "Publicar solo" apagado, el aviso "¿Lo subo?" trae botones Sí/No y tocarlos aprueba
o descarta, sin texto.

**Independent Test**: Simular el callback `publicasi:<accountId>` y verificar que se crea el lote
`linkedin-publicar` para esa cuenta.

### Tests for User Story 1 ⚠️

- [x] T005 [P] [US1] Test en `Tests/HirebarUseCaseTests/CommandFlowTests.swift` (o un archivo
  nuevo `ContentPublishButtonsTests.swift`): con una cuenta con `autoPublish == false` y un
  borrador listo, al terminar la preparación el `askPerson`/`questions` capturado trae dos
  botones, con callbacks `publicasi:<accountId>` y `publicano:<accountId>` (FR-001)
- [x] T006 [P] [US1] Test: enviar el callback `publicasi:<accountId>` crea un lote
  `linkedin-publicar` para esa cuenta, mismo resultado que escribir "publica" (FR-002)
- [x] T007 [P] [US1] Test: enviar el callback `publicano:<accountId>` no publica y responde igual
  que "post \<cuenta\> salta" (FR-003)

### Implementation for User Story 1

- [x] T008 [US1] En `Sources/HirebarApplication/ContentCommands.swift`, agregar
  `approvePendingDraft(_ accountId: String)` que resuelve la cuenta por id directo (sin pasar por
  `draftAccount`/detección de palabras) y llama `publishOnly[accountId] = nil;
  runScheduled(.linkedInPublish, manual: true, account: accountId)` (depende de T001) (FR-002)
- [x] T009 [US1] En el mismo archivo, agregar `skipPendingDraft(_ accountId: String, to
  destination: ChatDestination)` con el mismo efecto que el comando `post <cuenta> salta` hoy
  (reusar esa lógica en vez de duplicarla) (depende de T001) (FR-003)
- [x] T010 [US1] En `Sources/HirebarApplication/Commands.swift`, despachar `.publishApprove` →
  `approvePendingDraft(command.argument ?? "")` y `.publishSkip` →
  `skipPendingDraft(command.argument ?? "", to: destination)` en `performContent`; agregar ambos
  casos a `contentOnlyKinds` (depende de T008, T009)
- [x] T011 [US1] En `Sources/HirebarApplication/ControllerResults.swift` (`sendSlides`), cambiar
  la pregunta `ask` de texto a `askPerson(ask, buttons: [[("Sí, publicar",
  "publicasi:\(account.id)"), ("No", "publicano:\(account.id)")]], to: .work)` cuando
  `!account.autoPublish` (mismo destino que ya usa hoy esa pregunta) (depende de T003) (FR-001)
- [x] T012 [US1] En `Sources/HirebarApplication/VoicedVideo.swift` (`finishPreparation`), mismo
  cambio que T011 pero con `to: .social` (mismo destino que ya usa hoy esa pregunta) (depende de
  T003) (FR-001)
- [x] T013 [US1] Agregar los textos nuevos ("Sí, publicar") al String Catalog (correr
  `scripts/strings.sh` y commitear el catálogo actualizado)

**Checkpoint**: Historia 1 funciona de punta a punta de forma independiente.

---

## Phase 4: User Story 2 - Publicación automática sin preguntar (Priority: P2)

**Goal**: Con "Publicar solo" prendido, sigue publicando directo sin botones ni pregunta.

**Independent Test**: Con `autoPublish == true`, al terminar de preparar, no se llama
`askPerson` ninguna vez.

### Tests for User Story 2

- [x] T014 [P] [US2] Test: con `autoPublish == true`, terminar la preparación no dispara
  `askPerson`/`questions`; el lote `linkedin-publicar` se crea solo (ya debería pasar hoy; este
  test fija el comportamiento como regresión) (FR-004)

**Checkpoint**: No se rompe nada de lo que ya funcionaba.

---

## Phase 5: User Story 3 - Decir "publica" por texto sigue funcionando (Priority: P3)

**Goal**: Escribir "publica" sigue aprobando igual que tocar el botón.

**Independent Test**: Con el aviso ya enviado (por botón o por texto), escribir "publica" aprueba.

### Tests for User Story 3

- [x] T015 [P] [US3] Test: con un borrador pendiente, escribir "publica" aprueba igual que T006
  (FR-005)

**Checkpoint**: El camino de texto no se rompió con los cambios de las historias 1-2.

---

## Phase 6: User Story 4 - "Publica en \<red\>" ya no se confunde con la primera publicación (Priority: P1)

**Goal**: Con una publicación pendiente de aprobar, una frase que mencione una red aprueba la
pendiente en vez de intentar un reintento.

**Independent Test**: Con un borrador pendiente y sin publicación previa, "publica en linkedin"
aprueba la cuenta pendiente.

### Tests for User Story 4 ⚠️

- [x] T016 [P] [US4] Test: con un borrador pendiente para la única cuenta de contenido y ninguna
  publicación previa, escribir "publica en linkedin" crea el lote `linkedin-publicar` (mismo
  resultado que T006), no el mensaje de "no encontré la última publicación" (FR-006, Clarifications)
- [x] T017 [P] [US4] Test: sin borrador pendiente, con una publicación previa, "publica \<red\>"
  sigue reintentando esa red como hoy (no-regresión de `RetryPublish`) (FR-007)

### Implementation for User Story 4

- [x] T018 [US4] En `Sources/HirebarApplication/Commands.swift`, en `performContent` caso
  `.publish`: antes de revisar `command.words.contains(where: { networks.network(named: $0) !=
  nil })`, resolver primero si hay una cuenta con borrador pendiente (misma resolución que
  `draftAccount(named: command.words.first, ...)`); si existe, aprobarla directo (mismo camino que
  T008) sin mirar palabras de red; solo si no hay ninguna pendiente, caer al camino actual de
  `retryPublish(command.words)` (depende de T008, T016, T017) (FR-006)

**Checkpoint**: El bug reportado (publicar confundido con reintento) está resuelto y probado.

---

## Phase 7: User Story 5 - El aviso de reintento responde en el chat donde se escribió (Priority: P2)

**Goal**: Cuando el reintento no encuentra nada, responde en el chat de origen, no siempre en
redes.

**Independent Test**: Comando de reintento sin resultado, escrito desde `.work`, responde en
`.work`; desde `.social`, responde en `.social`.

### Tests for User Story 5 ⚠️

- [x] T019 [P] [US5] Test: comando de reintento sin publicación previa, escrito desde `.work`
  (simulando el mensaje con `from: .work` / sin canal social conectado), responde en `.work`
  (FR-008)
- [x] T020 [P] [US5] Test: mismo comando, con el canal social conectado y el mensaje llegando por
  `.social`, responde en `.social` (FR-008)

### Implementation for User Story 5

- [x] T021 [US5] En `Sources/HirebarApplication/RetryPublish.swift`, cambiar
  `retryPublish(_ words: [String])` a `retryPublish(_ words: [String], to destination:
  ChatDestination)` y reemplazar los `reply(to: .social, ...)` de esa función por `reply(to:
  destination, ...)` (depende de T019, T020)
- [x] T022 [US5] En `Sources/HirebarApplication/Commands.swift`, pasar `destination` desde
  `performContent` a la llamada de `retryPublish` (ajustar T018 para threadear el parámetro)
  (depende de T018, T021)

**Checkpoint**: Las 5 historias pasan juntas; `RetryPublish` ya no tiene un chat fijo.

---

## Phase 8: Polish & Cross-Cutting Concerns

- [x] T023 Actualizar `ARCHITECTURE.md` §4.2 con la fila nueva de `contracts/telegram-commands.md`
- [x] T024 Correr `scripts/coverage.sh` y `scripts/lint.sh origin/develop` en verde
- [ ] T025 Ejecutar los 6 escenarios de `quickstart.md` contra el build real

---

## Dependencies & Execution Order

- **Foundational (T001-T004)**: bloquea todo lo demás.
- **US1 (T005-T013)**: depende solo de Foundational; es el MVP.
- **US2 (T014)**: depende solo de Foundational; puede ir en paralelo con US1 (es solo un test de
  no-regresión).
- **US3 (T015)**: depende de US1 (T008, para que exista el lote a aprobar por texto también).
- **US4 (T016-T018)**: depende de US1 (T008, reutiliza `approvePendingDraft`).
- **US5 (T019-T022)**: depende de US4 (T018 pasa a threadear `destination` hacia `retryPublish`).
- **Polish (T023-T025)**: depende de todas las historias.

## Parallel Example: Foundational

```bash
Task: "Agregar CommandKind publishApprove/publishSkip en CommandParser.swift"
Task: "Agregar verbos publicasi/publicano en Resources/comandos.json"
Task: "Agregar helper de botón en EngineHarness.swift"
```

## Implementation Strategy

### MVP first

1. Foundational (T001-T004).
2. US1 (T005-T013) — resuelve la queja de UX (botones en vez de texto).
3. US4 (T016-T018) — resuelve el bug activo (ambigüedad con reintento).
4. US5 (T019-T022) — resuelve el chat equivocado del reintento.
5. US2/US3 quedan cubiertas como tests de no-regresión en cualquier punto después de US1.
6. Polish.

## Notes

- Ninguna tarea toca `HirebarDomain`: todo el cambio vive en `HirebarApplication` y sus tests,
  acorde al principio VIII (arquitectura hexagonal) y a `plan.md`.
