---

description: "Tareas de implementación: Conectar Gmail por OAuth nativo y enviar correos sin la IA"
---

# Tasks: Conectar Gmail por OAuth nativo y enviar correos sin la IA

- [x] T001 Puertos `EmailSender` y `GoogleOAuthFlow`, caso de uso `EmailChannelSetup` en `HirebarApplication` (FR-001, FR-002, FR-003, US1)
- [x] T002 `EngineAdapters` y `Controller` exponen `email`/`emailChannel`; `Config.gmailAddress` (FR-002, FR-003, US1)
- [x] T003 Target `HirebarGmail`: `GoogleOAuth` (PKCE, loopback, extracción del correo) y `GmailSender` (refresh + `gmail.send`) (FR-002, FR-004, US1, US2)
- [x] T004 `ControllerRuns`/`ControllerEmailSend.runEmailBatch` bifurcan `.prospectingSend` fuera de la IA; `saveActionLog` en `ExecutionStateStore`/`FileExecutionStateStore` (FR-004, FR-005, FR-006, US2)
- [x] T005 `AgentPrompts.swift` deja de generar el prompt de ejecución para `.prospectingSend`; se quita `approvedEmails(for:)` (FR-004, US2)
- [x] T006 UI: `EmailSettingsView`/`EmailSettingsModel`, página `SettingsPage.email` en Ajustes, con la guía de Google Cloud Console (FR-001, US1)
- [x] T007 Tests: `GoogleOAuthTests`, `GmailSenderTests` (HirebarGmailTests, sin red real); `EmailChannelSetupTests`, `ProspectingEmailExecutionTests` (HirebarUseCaseTests) (SC-001, SC-002, SC-003)
- [x] T008 `swift build`, `swift test`, `scripts/coverage.sh`, `scripts/check-conventions.sh`, `scripts/strings.sh` en verde
