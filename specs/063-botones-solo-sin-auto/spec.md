# Spec 063: Quitar los botones Sí/No cuando el agente tiene envío automático

## Problema

`Notifier.announce()` siempre mandaba el mensaje de Telegram con los botones de confirmación
("Sí, enviar/postular a todas" / "No"), sin importar si el agente que avisa tiene `autoApprove`
activado. Cuando está activado, el pie del mensaje ya dice que la IA está procesando la lista
sola (`"ya está procesando"` / `"ya está revisando y postulándote"`), pero los botones seguían
apareciendo igual: confunden, porque sugieren que hace falta confirmar algo que ya se está
haciendo.

## Solución

`announce()` recibe un parámetro `showButtons: Bool = true`. Cuando es `false`, se manda el
mismo mensaje con el mismo contenido (título, items, pie) pero sin teclado inline. Los 4 sitios
que ya calculan `auto` antes de llamar a `announce()` (`ControllerResults.offer`,
`FreelanceRadar`, `JobRadar`) pasan `showButtons: !auto`. El aviso de `ControllerQuota` (lo que
queda fuera de cupo y necesita revisión manual aparte, aunque el resto del lote sea automático) y
el de `Controller.recoverInterrupted` (lotes que quedaron a medias) no cambian: siempre son
manuales, así que mantienen el valor por defecto (`true`).

## Criterios de aceptación

- SC-001: con `autoApprove` activado, el mensaje de Telegram no trae botones.
- SC-002: con `autoApprove` desactivado, el mensaje sigue trayendo los botones de siempre.
- SC-003: el informe de lo hecho (al terminar la corrida automática) no cambia; solo se quita el
  teclado del aviso inicial.

## Fuera de alcance

Los avisos de `ControllerQuota` y `recoverInterrupted`, que siempre requieren confirmación manual
independientemente de `autoApprove`.
