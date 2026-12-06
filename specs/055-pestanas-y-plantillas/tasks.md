---

description: "Tareas de implementación: Una pestaña por sitio y plantillas de correo y de posts"
---

# Tasks: Una pestaña por sitio y plantillas de correo y de posts

- [x] T001 Regla de una sola pestaña por sitio en los 6 archivos de instrucciones; hashes previos en `Paths.swift` (FR-001, SC-001, US1)
- [x] T002 Modelo `ContentTemplate` en `HirebarDomain` (FR-002, US2, US3)
- [x] T003 Repositorio `ContentTemplateStore` en `HirebarStorage`, calco de `ContentAccountStore` (FR-002, FR-003, SC-002, US2, US3)
- [x] T004 `Repositories.swift` expone `contentTemplates`; `AgentPrompts.swift` inyecta el catálogo de plantillas de correo en `.prospecting`/`.followUp` y de post en `.linkedInDraft` (FR-004, FR-005, FR-006, FR-007, SC-003, US2, US3)
- [x] T005 UI: `TemplatesSettingsView`/`TemplatesSettingsModel`, fila "Plantillas" en Ajustes (FR-003, SC-002, US2, US3)
- [x] T006 Tests: repositorio de plantillas y catálogo en `AgentPrompts` según el modo (SC-002, SC-003)
- [x] T007 `swift build`, `swift test`, `scripts/coverage.sh`, `scripts/check-conventions.sh`, `scripts/lint.sh`, `scripts/strings.sh` en verde
