# Spec 068: Retención de datos editable en Ajustes

## Problema

`retencion.json` (RetentionPolicy: cuántos días se guarda cada tipo de dato antes de borrarse
solo) tampoco se copia nunca al workspace del usuario; se carga solo desde dentro de la app. A
diferencia de `motor.json`, todos sus campos son preferencia de usuario de bajo riesgo (perder
datos antes o usar más disco, nunca romper un mecanismo de seguridad).

## Solución

Mismo mecanismo que spec 067: `RetentionPolicy.effective(defaults:)`/`save(_:)`, con
`Paths.retentionOverride`. Ajustes → Horarios y retención (misma pantalla del spec 067) expone
**todos** los campos: `ejecucionesDias`, `listasDias`, `turnosDias`,
`seguimientosTerminadosDias`, `eventosDias`, `informesDias`, `grabacionesDias`, `videosDias`,
`descartadosDias` y `metricasSemanas`. `historialMaximoBytes`/`historialConservaBytes` no se
exponen en esta pantalla (serían bytes, no días; de bajo uso real) pero siguen viajando intactos
al guardar, igual que cualquier override completo.

## Criterios de aceptación

- SC-001: sin archivo de override, `effective(defaults:)` devuelve los valores bundled.
- SC-002: `save()` válido se ve reflejado en el siguiente `effective(defaults:)`.
- SC-003: `save()` rechaza `historialConservaBytes >= historialMaximoBytes` (regla ya existente
  en `decode`).

## Fuera de alcance

Exponer `historialMaximoBytes`/`historialConservaBytes` en la UI con sus propios campos.
