# Spec 085: Envío automático de contenido visible en el panel

## Problema

El panel rápido (`PanelView.swift`) muestra el toggle "Envío automático" para Empleo, Freelance y
Clientes, pero no para Contenido (`AgentCardData.canAutoApprove` excluía `.content`). El campo que
sí existía para contenido, `agent.autoApprove`, no es el que usa el flujo real de publicación: ese
flujo consulta `account.autoPublish` por cada cuenta de contenido (`ContentSettings.swift`,
`ControllerQuota.prepareScheduledExecution`). Mostrar el toggle del panel atado a
`agent.autoApprove` habría sido engañoso: se vería igual que los demás pero no controlaría nada.

## Solución

El panel pasa a reflejar y controlar `account.autoPublish` de las cuentas de contenido habilitadas:

1. `AgentCardData.canAutoApprove` incluye `.content`.
2. `PanelModel.card(_:)` calcula el estado del toggle para contenido como "automático" solo si
   todas las cuentas de contenido habilitadas tienen `autoPublish == true`.
3. `AutoPublishConfirmation.toggleAll(_:networks:)` (nuevo) alterna `autoPublish` en todas las
   cuentas habilitadas a la vez, reutilizando el diálogo de confirmación que ya existía en Ajustes
   (`AutoPublish.explanation`).
4. `PanelModel.toggleAutoApprove(_:)` deriva a esa función para `.content` y mantiene
   `AutoSendConfirmation` para empleo/freelance/clientes.

## Fuera de alcance

- No cambia el comportamiento por cuenta en Ajustes → Contenido, que ya tenía su propio toggle
  ("Publicar solo, sin esperar 'publica'") desde antes.
- Con más de una cuenta de contenido, el toggle del panel es de todo-o-nada; el control fino por
  cuenta sigue solo en Ajustes.
