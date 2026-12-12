# Quickstart: Hirebar cierra las pestañas de Chrome de un lote interrumpido

Pruebas manuales, con Hirebar instalado desde esta rama, para validar el comportamiento sin
depender solo de XCTest.

## Escenario 1 — Timeout (US1)

1. Bajar `policy.corridas.maximum` temporalmente (o esperar) y lanzar un lote de contenido o de
   portales que abra Chrome.
2. Mientras corre, anotar qué pestañas nuevas aparecieron.
3. Dejar que se pase del límite.
4. Verificar: esas pestañas se cerraron solas; cualquier otra pestaña de Chrome que ya tenías
   abierta sigue intacta.

## Escenario 2 — Recuperación tras caída (US2)

1. Lanzar un lote que abra Chrome.
2. Forzar el cierre de Hirebar (⌘Q o matar el proceso) mientras el lote sigue corriendo, dejando la
   pestaña abierta.
3. Reabrir Hirebar y esperar `policy.corridas.recoveryDelay`.
4. Verificar: la pestaña que había quedado abierta se cierra; el lote vuelve a quedar `pendiente`
   como ya pasa hoy.

## Escenario 3 — Nunca tocar una pestaña propia (US3)

1. Abrir manualmente una pestaña de LinkedIn (o del sitio que vayas a usar) **antes** de lanzar el
   lote.
2. Lanzar un lote que también use LinkedIn y que termine interrumpido (timeout o caída).
3. Verificar: la pestaña que abriste tú antes del lote sigue abierta; solo se cerró la nueva que
   abrió la IA.

## Escenario 4 — Lote sin Chrome

1. Lanzar un lote de un modo que no usa navegador (por ejemplo `perfil`/`semanal`).
2. Forzar timeout o caída.
3. Verificar: no se intenta ninguna acción sobre Chrome (sin pestañas cerradas, sin error en el
   log).
