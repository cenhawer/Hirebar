# Spec 082: Detección en vivo de ejecuciones colgadas

## Problema

La spec 077 dejó fuera de alcance un mecanismo de detección en vivo (leer la salida del proceso
mientras corre) porque esperaba que la regla de CAPTCHA/login bastara. El 2026-12-18 volvió a
pasar: el lote `p-20261218-070746-8f07` (prospección, perfil draft, 0 elementos) corrió la hora
completa y terminó con código 143 y salida vacía — pese a que `instrucciones-prospeccion.md` ya
tenía la regla de la spec 077. Minutos después, `r-20261218-080820-608e` (`.social`) tuvo el mismo
patrón exacto (ver spec 081 para su causa específica, ya corregida).

`ProcessAIRunner` (`Sources/HirebarAI/ProcessAIRunner.swift`) solo lee `output`/`errors` cuando el
proceso ya terminó (`terminationHandler`). Mientras corre, Hirebar no tiene ninguna señal de
progreso: no distingue "está trabajando normal" de "se quedó esperando algo indefinidamente" hasta
que se cumple la hora completa del watchdog (`policy.corridas.maximum`,
`ControllerRuns.swift:112-117` / `Controller.swift:251-259`).

## Alcance

Diseñar y documentar (en plan/tasks de esta spec, no en este documento) una señal de progreso que
el watchdog pueda observar mientras el proceso corre, para distinguir un lote sin avance real de
uno que simplemente tarda, y poder:
- Acortar el tiempo de espera cuando no hay avance, en vez de esperar siempre la hora completa.
- Dejar una pista en el log (`Log(agent:)`) de en qué parte se quedó, cuando el lote termina
  matado por el watchdog con salida vacía — hoy esos casos no dicen nada más que "superó 1 hora,
  se detiene" y "terminó con código 143".

Referencia de la spec 077 para la señal a reutilizar o imitar: `HIREBAR_BROWSER_UNAVAILABLE`.

## Fuera de alcance

- Este documento no implementa el mecanismo: abre la spec para que pase por
  `/speckit-clarify` → `/speckit-plan` → `/speckit-tasks` antes de tocar código.
