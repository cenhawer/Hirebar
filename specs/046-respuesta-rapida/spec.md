# Feature Specification: Responder rápido a los clientes

**Feature Branch**: `feature/HB-046-respuesta-rapida`

**Created**: 2026-12-06

**Status**: Done

**Input**: User Story 2 de la spec `046-mas-probabilidades` del fork de Victor: la revisión de
seguimientos solo corría dos veces al día (10 a.m. y 4 p.m.) y los clientes que respondían esperaban
hasta la siguiente revisión; el aviso llegaba con la misma prioridad que cualquier otro mensaje.

## Alcance portado

- `AgentTask(mode: .followUp, ...)` del agente Freelance pasó de `hours: [10, 16]` a
  `hours: [8, 10, 12, 14, 16, 18, 20]` con `windowHours: 2` (cada 2 horas, de 8 a.m. a 8 p.m.),
  tanto en el default de una instalación nueva (`Sources/HirebarDomain/Agents.swift`) como por
  migración para instalaciones existentes.
- Migración nueva (`Sources/HirebarStorage/FreelanceLoosening.swift::FollowUpSchedule`,
  `Resources/migraciones.json` → `seguimientoCada2Horas`, `WorkspaceSchema.followUpSchedule = 3`):
  cambia las horas solo si siguen siendo exactamente el valor viejo `[10, 16]`; si la persona ya las
  editó en Ajustes, se respeta su configuración (SC-002 de la spec original).
- Cuando una lista de seguimientos (`batch.mode == .followUp`, nunca prospección a clientes nuevos)
  trae una respuesta de cliente (`action == .replyToClient`), el aviso de Telegram ahora llega
  acompañado de una notificación nativa del Mac con sonido (`Notifier.announce(..., urgent:,
  urgentBody:)`, `Controller.offer` en `ControllerResults.swift`), con el título de la respuesta en
  el cuerpo de la notificación (no el texto genérico de "responde si/no"), y el encabezado arranca
  con "🔔 Cliente respondió · ". Telegram en sí no tiene un concepto real de prioridad/sonido por su
  Bot API; la urgencia se resuelve con la notificación nativa, igual que ya lo validó Victor en su
  fork.
- `Resources/inicial/instrucciones-seguimiento.md`: el seguimiento automático por silencio pasa de
  48 horas a 3 días, y ya no depende de "aportar algo nuevo" — si el último mensaje de esa propuesta
  es del agente y pasaron 3 días sin respuesta del cliente, propone un seguimiento corto, una sola
  vez por conversación.

## No portado (fuera de alcance de esta sub-entrega)

- El resumen diario de 8:30pm (User Story 3) y la API de Torre (User Story 4) quedan para
  sub-entregas separadas.
- Spec 047, explícitamente después de terminar toda la 046.

## Success Criteria

- `FreelanceLooseningTests.testTheFollowUpScheduleMovesToEvery2HoursOnlyWhenUntouched`: con las
  horas viejas sin editar, migra a cada 2 horas; con las horas ya editadas por la persona, no las
  toca.
- `NotifierTests.testAnUrgentAnnounceAlsoShowsAMacNotificationWhileStillSendingToTelegram` /
  `testANonUrgentAnnounceNeverTouchesTheMacNotifications`: el aviso urgente también dispara la
  notificación del Mac; uno normal no la toca.
