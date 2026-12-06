# Feature Specification: Lista "Postula tú"

**Feature Branch**: `feature/HB-046-postula-tu`

**Created**: 2026-12-06

**Status**: Done

**Input**: User Story 1 de la spec `046-mas-probabilidades` del fork de Victor: cuando la IA no
puede postular sola (el sitio pide crear cuenta, contraseña o resolver un CAPTCHA), hoy solo queda
una línea en `postulaciones.md` con "PENDIENTE" — la persona tiene que ir a buscarla a mano.
Debería llegarle un resumen a las 7pm con esas vacantes para postular ella misma.

## Alcance portado

- La IA ya marcaba PENDIENTE con un motivo libre cuando no podía actuar sola; se estandarizó ese
  motivo a `"cuenta externa: <qué pide>"` (`Resources/inicial/instrucciones-empleo.md`) para que la
  app pueda distinguir este caso de otros PENDIENTE (ej. "no cumple años de experiencia").
- `PostulaTu.detect(from:items:at:)` (`Sources/HirebarApplication/PostulaTu.swift`) revisa los
  veredictos de `ExecutionVerification` tras cada lote de empleo verificado
  (`ControllerRuns.verify`) y guarda en un repositorio nuevo (`postula-tu.json`,
  `PostulaTuRepository`/`FilePostulaTuRepository`) los que son PENDIENTE con ese motivo.
- A las 7pm (`motor.json` → `programador.horaPostulaTu`, antes solo existía la hora de limpieza
  dominical), si hay vacantes pendientes de menos de 5 días, `Scheduler` manda un único mensaje de
  Telegram con hasta 10 (las más recientes primero), cada una con un botón "Hecho".
- Tocar "Hecho" (comando `hecho`/`postulatu`, nuevo `CommandKind.postulaTuDone`) saca la vacante de
  la lista y antepone una línea `ENVIADA (a mano)` en `postulaciones.md`, con el mismo formato que
  ya usa la IA (fecha, empresa, cargo, canal, enlace, estado).
- Las vacantes de más de 5 días dejan de aparecer en el resumen (se podan del archivo la próxima
  vez que se detecta una nueva, no hace falta limpieza aparte).

## Casos borde

- Si el `detail` de la oferta no trae empresa en su segundo segmento (caso de Magneto, que solo
  trae `"Magneto · revisar salario"`), la entrada queda con `company` vacío en vez de mostrar un
  dato equivocado; el digest y la línea de `postulaciones.md` dicen "empresa sin identificar".
- El motivo se compara normalizado (sin mayúsculas ni espacios extra) contra `"cuenta externa:"`
  (con los dos puntos), para no confundirlo con un motivo que solo empieza con las mismas palabras
  (ej. "cuenta externamente verificada...").
- Si el mismo `itemId` vuelve a aparecer en un batch posterior (la IA lo volvió a marcar PENDIENTE),
  se refresca con los datos nuevos (título, empresa, fecha) en vez de quedarse con los viejos.

## No portado (fuera de alcance de esta sub-entrega)

- El resto de la spec 046 (seguimiento freelance cada 2h, resumen diario 8:30pm, API de Torre) se
  trabaja en sub-entregas separadas, en el orden acordado con el usuario.
- Spec 047 (embudo de empleo alineado), explícitamente después de terminar toda la 046.

## Success Criteria

- `PostulaTuTests.testDetectOnlyKeepsPendingItemsWithTheCuentaExternaMarker`: un PENDIENTE con
  motivo "cuenta externa: ..." entra a la lista; uno con otro motivo, o un `.done`, no.
- `PostulaTuTests.testPendingDropsEntriesOlderThanFiveDaysAndSortsNewestFirst`: filtra por
  antigüedad y ordena de más reciente a más antigua.
- `PostulaTuTests.testDigestListsUpToTenWithAHechoButtonEach`: con más de 10 pendientes, el resumen
  muestra solo 10 (las más recientes) y cada una lleva su botón "Hecho" con el id correcto.
- `PostulaTuStoreTests.testMarkSentRemovesTheEntryAndPrependsAnEnviadaLineToPostulaciones`: tocar
  "Hecho" saca la entrada del repositorio y deja la línea ENVIADA arriba de `postulaciones.md`.
- `PostulaTuStoreTests.testAddDropsEntriesOlderThanFiveDaysFromStorage`: el archivo no crece sin
  límite con vacantes nunca marcadas.
