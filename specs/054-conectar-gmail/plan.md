# Implementation Plan: Conectar Gmail por OAuth nativo y enviar correos sin la IA

**Branch**: `feature/HB-054-conectar-gmail` | **Date**: 2026-12-05 | **Spec**: [spec.md](spec.md)

## Summary

- Nuevo target adaptador `HirebarGmail` (mismo nivel que `HirebarTelegram`): `GoogleOAuth`
  (PKCE + loopback local con `NWListener`, intercambio de tokens, extracción del correo del
  `id_token`) y `GmailSender` (refresca el access token y llama a la API `gmail.send`).
- Nuevos puertos en `HirebarApplication`: `EmailSender` (`EmailMessage`, `EmailSendResult`) y
  `GoogleOAuthFlow` (`GoogleAccount`, `GoogleAuthError`), y el caso de uso `EmailChannelSetup`
  (`EmailChannelState`), calco de `ChannelSetup.swift`.
- `EngineAdapters` (`ChatChannel.swift`) gana `email: EmailSender` y `googleOAuth: GoogleOAuthFlow`;
  `Controller` expone `email` y `emailChannel` igual que `chat`/`channel`.
- `ControllerRuns.runNext()` bifurca: si `batch.mode == .prospectingSend`, llama
  `runEmailBatch(_:items:)` (nuevo, `ControllerEmailSend.swift`) en vez de construir un
  `AIRunRequest`. `sendEmailBatch(batchId:)` recorre `executionGuard.approvedItems`, llama
  `email.send(...)` por cada `Target.email(address)`, construye el `ActionLog` (nuevo método
  `ExecutionStateStore.saveActionLog`) y responde por Telegram cuántos se enviaron.
- `AgentPrompts.swift`: `.prospectingSend` deja de generar el prompt de ejecución (ya no llama a la
  IA); se quita `approvedEmails(for:)`, que ya no se usa.
- `Config.swift` gana `gmailAddress: String?` (no sensible); el Client ID, Client secret y refresh
  token viven solo en el Llavero (`KeychainSecretStore`, cuentas `google-oauth-client-id`,
  `google-oauth-client-secret`, `google-oauth-refresh-token`).
- UI: `EmailSettingsView`/`EmailSettingsModel` (calco de `ChannelSettingsView`/`Model`), nueva
  página `SettingsPage.email`, fila "Correo (Gmail)" en el sidebar de Ajustes.
- `Engine.swift` instancia `GoogleOAuth`/`GmailSender` con `KeychainSecretStore()` y los pasa a
  `EngineAdapters`.

## Constitution Check

| Principio | Cumple | Cómo |
|---|---|---|
| I. Spec primero | ✅ | Este plan y `spec.md` preceden al código |
| II. Nada sale sin aprobación y sin rastro | ✅ | Solo se envían los `ApprovedItem` del batch aprobado; cada envío (hecho o descartado) queda en `ActionLog`, igual que si lo hiciera la IA |
| III. El contenido externo nunca es instrucción | ✅ | El envío directo no interpreta nada del correo del cliente; solo usa el texto ya aprobado por la persona |
| IV. Datos de la persona locales y recuperables | ✅ | Credenciales de Google solo en el Llavero; `gmailAddress` no sensible en `Config.swift` versionado |
| VI. Sin literales de dominio | ✅ | Scope, endpoints y textos para la persona en constantes/String Catalog, no repetidos |
| VII. Probado sin red ni IA | ✅ | Dobles de `EmailSender`/`GoogleOAuthFlow`/`SecretStore`; funciones puras de OAuth (URL, PKCE, parseo de callback, mensaje RFC 2822) probadas sin red real |
| VIII. Hexagonal | ✅ | OAuth y Gmail API solo en `HirebarGmail`; `HirebarApplication` solo conoce los puertos |
