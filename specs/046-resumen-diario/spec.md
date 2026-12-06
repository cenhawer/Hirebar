# Feature Specification: Resumen diario

**Feature Branch**: `feature/HB-046-resumen-diario`

**Created**: 2026-12-06

**Status**: Done

**Input**: User Story 3 de la spec `046-mas-probabilidades` del fork de Victor: al final del día no
había ninguna forma de saber de un vistazo cuánto se envió, cuántos respondieron o si algo se trabó
sin ir a revisar cada agente por separado.

## Alcance portado

- Nuevo repositorio `DailySummaryRepository`/`FileDailySummaryRepository`
  (`resumen-diario.json`, 10 días de historial): cuenta envíos reales (`ActionRecord.outcome ==
  .done`, mismo gancho que "Postula tú" en `ControllerRuns.verify`) agrupados por portal y por día,
  para empleo y freelance por separado, y respuestas de clientes recibidas (mismo conteo que ya
  dispara el aviso urgente en `ControllerResults.offer`).
- A las 8pm (`motor.json` → `programador.horaResumenDiario`; se redondeó a la hora como el resto
  del programador, en vez de las 8:30pm exactas de la spec original, porque el programador de
  Hirebar solo tiene granularidad de horas completas), `Scheduler.sendDailySummary` arma y envía un
  mensaje con: enviados hoy y en la semana por portal (empleo y freelance), respuestas de clientes
  hoy, pendientes en "Postula tú", agentes en pausa y sesiones de Claude Code fallidas hoy.
- Si no hubo ningún envío (empleo ni freelance) ese día, el mensaje arranca con una advertencia y
  una causa probable: agente en pausa (si hay alguno), sesión de Claude Code fallida, o "nada pasó
  los filtros" como motivo por defecto.

## No portado (fuera de alcance de esta sub-entrega)

- Dos causas de la spec original quedan fuera del detector automático porque exigían
  instrumentación nueva en capas que hoy no tienen acceso al repositorio de métricas
  (`HirebarPortals` es ajeno a `stores`): "límite de LinkedIn alcanzado" (la bandera `limited` de
  `LinkedInSource` es hoy puramente local a la función y no se persiste) y "la app estuvo apagada"
  (no hay una marca de tiempo de "último tick" que sobreviva reinicios para distinguirlo de
  "simplemente no hay nada pasando"). Si se necesitan, son una sub-entrega aparte.
- Si el día cambia sin que `controller.isIdle` se vuelva `true` ni una sola vez (p. ej. una sesión
  colgada toda la tarde), el resumen de ese día no se envía y no queda ningún aviso de que se
  perdió. No se agregó ese aviso en esta sub-entrega; es una limitación conocida.
- User Story 4 (API de Torre) y spec 047 quedan para después, en el orden acordado.

## Success Criteria

- `DailySummaryStoreTests`: agrupa envíos por portal y por modo (ignora prospección/otros modos),
  acumula respuestas del día, suma correctamente la semana ISO completa, y poda más allá de 10 días.
- `DailySummaryMessageTests`: un día con actividad lista los totales por portal y por semana sin la
  advertencia; un día sin actividad arranca con "⚠️" y la causa probable por defecto; un agente en
  pausa es la causa reportada por encima de cualquier otra; una sesión de Claude Code fallida se
  reporta incluso en un día con actividad normal.
