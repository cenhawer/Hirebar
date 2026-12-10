# Spec 069: Cupos de freelance editables en Ajustes

## Problema

`cupos.json` (`restantes`/`total`/`renueva`/`revisado` por plataforma: `freelancer`, `workana`)
ya es un archivo del workspace del usuario (`Quotas.url = Paths.workspaceFile("cupos.json")`),
pero nada en el código lo escribe nunca: `Quotas.load()` solo lee. El dato es intrínsecamente
manual — se actualiza cada vez que la plataforma avisa cuánto cupo queda o cuándo renueva — así
que hoy el usuario tiene que editarlo a mano con un editor de texto.

## Solución

`Quotas.save(_:)` escribe el diccionario completo, igual formato que `load()` espera. Ajustes →
"Cupos de freelance" expone los 4 campos de cada plataforma (Freelancer.com, Workana):
`restantes`, `total`, `renueva` (texto `yyyy-MM-dd`), `revisado` (texto `yyyy-MM-dd`). Todos
quedan `nil` si el campo se deja vacío, igual que hoy.

## Criterios de aceptación

- SC-001: sin archivo, `load()` sigue devolviendo vacío (comportamiento sin cambios).
- SC-002: `save()` se ve reflejado en el siguiente `load()`.
- SC-003: la UI deja vacío cualquier campo opcional sin forzar un valor.

## Fuera de alcance

Validar el formato de fecha de `renueva`/`revisado` — son texto libre tal como ya los consume
`Quotas.day(_:)`, que ignora silenciosamente un valor que no calce.
