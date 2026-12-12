---

description: "Task list for feature implementation"
---

# Tasks: La publicación en LinkedIn asume perfil personal, no empresa

**Input**: Design documents from `specs/079-linkedin-perfil-personal/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, quickstart.md

**Tests**: Incluidos (principio VII de la constitución: cada `SC-###` tiene al menos un test).

**Organization**: Una sola historia de usuario principal (P1) con el fix; la segunda historia
(P2, no regresión del caso empresa) ya está cubierta por un test existente y solo se re-valida.

## Format: `[ID] [P?] [Story] Description`

## Phase 1: Setup

No aplica: no hay estructura nueva que crear (archivo y test ya existen).

## Phase 2: Foundational

No aplica: no hay prerrequisito bloqueante distinto del propio cambio.

---

## Phase 3: User Story 1 - Publicar en un perfil personal de LinkedIn con solo el usuario (Priority: P1) 🎯 MVP

**Goal**: Un handle de LinkedIn de solo usuario resuelve al perfil personal
(`/in/{usuario}`), no a una página de empresa inexistente.

**Independent Test**: `profileURL(of: linkedin, handle: "cenhawer")` devuelve
`https://www.linkedin.com/in/cenhawer`.

### Tests for User Story 1 ⚠️

> Escribir estos tests primero; deben fallar antes del cambio en `redes.json`.

- [x] T001 [P] [US1] Agregar caso en `Tests/HirebarApplicationTests/NetworkCatalogTests.swift`
  (en `testProfileLinksUseTheTemplateOrTheLinkThePersonWrote`) que verifique
  `catalog.profileURL(of: ContentNetwork(rawValue: "linkedin"), handle: "cenhawer") ==
  "https://www.linkedin.com/in/cenhawer"` (FR-001, SC-001)
- [x] T002 [P] [US1] Agregar caso en el mismo test que verifique
  `catalog.profileURL(of: ContentNetwork(rawValue: "linkedin"), handle: "@cenhawer") ==
  "https://www.linkedin.com/in/cenhawer"` (recorte del `@`, FR-001, SC-001)

### Implementation for User Story 1

- [x] T003 [US1] Cambiar `"perfil"` de la entrada `linkedin` en `Resources/redes.json` de
  `"https://www.linkedin.com/company/{usuario}"` a `"https://www.linkedin.com/in/{usuario}"`
  (depende de T001, T002 — deben fallar antes de este cambio) (FR-001)

**Checkpoint**: T001/T002 pasan; `testTheBundledCatalogHasTheFourCompanyNetworks` sigue pasando
sin cambios.

---

## Phase 4: User Story 2 - Seguir publicando en una página de empresa cuando corresponde (Priority: P2)

**Goal**: Una cuenta con el handle de LinkedIn como URL completa de página de empresa no cambia de
comportamiento.

**Independent Test**: `testProfileLinksUseTheTemplateOrTheLinkThePersonWrote` (caso ya existente,
línea 32-34) sigue pasando tal cual, sin modificarlo.

### Tests for User Story 2

- [x] T004 [US2] Correr `testProfileLinksUseTheTemplateOrTheLinkThePersonWrote` después de T003 y
  confirmar que el caso existente de `linkedin.com/company/vm-software-solution` sigue pasando sin
  tocarlo (FR-002, SC-002) (depende de T003)

**Checkpoint**: Las dos historias pasan juntas; ningún otro test de `NetworkCatalogTests.swift` se
rompe.

---

## Phase 5: Polish

- [x] T005 Correr `scripts/coverage.sh` y `scripts/lint.sh origin/develop` en verde (Done When del
  repo)
- [ ] T006 Ejecutar el Escenario 3 de `quickstart.md` (validación manual end-to-end con la cuenta
  real de Cenhawer) y confirmar que ya no aparece "URGENTE: sesión cerrada en LinkedIn" por la
  página de empresa inexistente

---

## Dependencies & Execution Order

- T001, T002 en paralelo (mismo archivo pero asserts independientes; si se prefiere evitar
  conflicto de edición simultánea, hacerlos secuenciales en el mismo commit).
- T003 depende de que T001/T002 existan y fallen primero (TDD).
- T004 depende de T003 (re-validación de no-regresión).
- T005/T006 depende de T001-T004 completos.

## Implementation Strategy

### MVP

Fases 3 (T001-T003) resuelven el bug reportado. Fase 4 (T004) confirma que no se rompió el caso de
empresa. Fase 5 cierra con las validaciones de calidad del repo y la comprobación manual real.

## Notes

- No hay tareas `[P]` entre historias porque T003 es un único cambio de dato que satisface ambas
  historias a la vez; la "independencia" de US2 es de verificación (no-regresión), no de
  implementación separada.
