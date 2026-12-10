# Spec 067: Horarios del motor editables en Ajustes

## Problema

`motor.json` (EnginePolicy) solo se carga desde dentro de la app (`EnginePolicy.bundled(in:)`,
`Resources/motor.json`); nunca se copia al workspace del usuario, así que no hay ninguna forma de
cambiar nada ahí sin recompilar. Mezcla dos tipos de campos muy distintos: horarios de
preferencia (`horaResumenDiario`, `horaPostulaTu`, `horaSombra`, `horaLimpiezaDomingo`, horas del
carrusel) y constantes de seguridad del motor (`corridas.maximoMinutos` — el timeout que dispara
el watchdog del spec 060 —, `vigilanciaSegundos`, `recuperacionSegundos`, los `toleranciaSegundos`
internos).

## Solución

Se agrega una capa de "archivo de usuario sobre-escribe al bundled" igual a la que ya tiene
`search-profile.json`: `EnginePolicy.effective(defaults:)` lee `motor.json` en el workspace si
existe (y es válido) y si no, usa el valor bundled; `EnginePolicy.save(_:)` valida (reutilizando
`decode`) y escribe ahí.

Ajustes → Horarios y retención expone **solo** los 7 campos de horario de `programador`
(`Scheduler`) con Steppers 0–23: `horaPostulaTu`, `horaResumenDiario`, `horaSombra`,
`horaLimpiezaDomingo`, `carruselSilencioDesde`, `carruselSilencioHasta`, `carruselHoraAlterna`.
Los campos de `corridas` y los `revisionSegundos`/`toleranciaSegundos` internos de `radares` y
`programador` quedan fuera de la UI a propósito.

## Criterios de aceptación

- SC-001: sin archivo de override, `effective(defaults:)` devuelve los valores bundled.
- SC-002: `save()` válido se ve reflejado en el siguiente `effective(defaults:)`.
- SC-003: `save()` con una hora fuera de 0–23 se rechaza y no escribe nada.
- SC-004: la UI solo deja editar los 7 campos de horario, nunca los de timeout/watchdog.

## Fuera de alcance

Exponer `corridas.maximoMinutos`, `vigilanciaSegundos`, `recuperacionSegundos`, o cualquier
`revisionSegundos`/`toleranciaSegundos` interno — son constantes de seguridad del motor, no
preferencia de usuario; tocarlas mal podría romper la detección de procesos colgados (spec 060).
