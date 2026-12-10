# Spec 074: Seis correcciones en el motor y en la aprobación de lotes

## Problema

Revisión de solo lectura sobre `develop` (después de liberar v0.5.1) que encontró seis fallas
nuevas en el motor y en la aprobación/ejecución de lotes:

1. **El horario del carrusel seguía sin aplicar sin reiniciar.** El fix de hoy hizo que
   `Scheduler.updatePolicy` aplicara en caliente un cambio de horario guardado en Ajustes, pero
   `Controller` tenía su propia copia de `EnginePolicy` fijada en el `init` (`let policy`) y nunca
   actualizada. `StaggeredPublish.publishVideoFirst` usa `policy.programador` (la copia del
   `Controller`, no la del `Scheduler`) para calcular la hora del carrusel diferido, así que un
   cambio de horario en Ajustes seguía sin aplicarse a esa cuenta hasta reiniciar Hirebar.
2. **`publishOnly.removeAll()` borraba la restricción "publicar solo video" de todas las
   cuentas.** `ControllerRuns.finished` limpiaba el diccionario completo `publishOnly` al terminar
   cualquier lote `.linkedInPublish`, no solo el de la cuenta que acababa de terminar. Si la cuenta
   A fijaba su restricción y su lote quedaba en cola mientras el de la cuenta B corría, al terminar
   B se borraba también la restricción de A: cuando el lote de A salía de la cola, publicaba video y
   carrusel juntos en vez de solo el video.
3. **Reintentar un lote interrumpido perdía el historial de cupo ya contado.**
   `FileExecutionStateStore.save` sobrescribía por completo el archivo de verificación de un lote
   (indexado solo por su id) en vez de combinarlo con lo que ya había ahí. Si una sesión se cortaba
   a medias (`ControllerApprovals.settleInterruptedExecution` guardaba una verificación parcial) y
   luego se reintentaba el mismo lote (`ControllerRuns.finished` volvía a llamar `verify`), la
   segunda verificación reemplazaba la primera en vez de sumarse, y `consumedActions` contaba menos
   acciones de las que en realidad se habían hecho ese día.
4. **Reintentar manualmente durante la espera de un reintento automático de Chrome podía borrar
   la aprobación del lote en curso.** El fix de hoy añadió la condición `batch.status == .pending`
   al timer de reintento automático de Chrome, pero su rama `else` seguía liberando la aprobación
   sin condición. Si la persona respondía "si" a mano antes de que venciera el temporizador
   automático (el lote ya pasó a `.running`), ese timer, cuando por fin se disparaba, veía un
   estado distinto de `.pending` y liberaba de todos modos la aprobación del reintento manual que
   estaba en curso, antes de que corriera su propia verificación.
5. **`Metrics.load()` podía destruir el historial si la lectura fallaba de forma transitoria.**
   `load()` no distinguía "el archivo no existe todavía" (primera vez, objeto vacío está bien) de
   "el archivo existe pero no se pudo leer o parsear" (corrupto, o a medio sincronizar por iCloud):
   en ambos casos devolvía un objeto casi vacío en silencio, que `bump()`/`event()` rellenaban y
   `save()` terminaba escribiendo sobre el archivo real, borrando el historial acumulado.
6. **Posible variante residual del bug de reintento de Chrome ya arreglado hoy.** Se investigó si
   el fix de hoy (`batch.status == .pending`) dejaba abierto el mismo camino que el punto 4; resultó
   ser el mismo origen, así que se corrige junto con el punto 4 en vez de por separado.

Se revisó también si los stores de archivo sin lock (`BatchStore`, `Metrics`,
`DailySummaryStore`, `PostulaTuStore`, `AgentStore`) tenían una condición de carrera real de
lectura-modificación-escritura, a diferencia de `FileRunStateRepository`, que sí usa `NSLock`.

## Solución

1. `Controller.policy` deja de ser constante y gana `updatePolicy(_:)` (mismo patrón que
   `Scheduler.updatePolicy`). `Engine.reloadSchedulerPolicy()` ahora también llama
   `controller.updatePolicy(effective)` con la política recién leída, así que
   `publishVideoFirst` usa el horario vigente sin reiniciar Hirebar.
2. `ControllerRuns.finished` ya no llama `publishOnly.removeAll()`: busca la cuenta del lote que
   acaba de terminar (`stores.batches.find(id: batchId)?.account`) y limpia solo
   `publishOnly[esaCuenta]`, dejando intacta la restricción de cualquier otra cuenta.
3. `FileExecutionStateStore.save` lee la verificación ya guardada para ese id de lote (si existe) y
   combina sus veredictos con los nuevos por `itemId` (el más reciente gana si se repite un id)
   antes de escribir, en vez de reemplazar el archivo completo. Así una verificación parcial
   seguida de su reintento suma las acciones de ambas, no solo las de la última.
4. El timer de reintento automático de Chrome (`ControllerRuns.handleBrowserUnavailable`) solo
   libera la aprobación en su rama `else` cuando el lote no está `.running` ni `.done`: si para
   entonces un reintento manual ya tomó el lote y lo está corriendo (o ya terminó con éxito), el
   timer vencido no le quita la aprobación a mitad de camino.
5. `Metrics.load()` devuelve `[String: Any]?`: un objeto vacío solo cuando el archivo nunca
   existió (`FileManager.fileExists` es `false`), y `nil` cuando existe pero no se pudo leer o
   parsear. `bump()` y `event()` usan `guard var root = load() else { return }`, así que un
   archivo corrupto o a medio sincronizar se deja intacto en vez de sobrescribirse con un historial
   casi vacío.
6. Mismo fix que el punto 4: no hace falta un cambio separado.

No se agregó ningún `NSLock` a `BatchStore`, `Metrics`, `DailySummaryStore`, `PostulaTuStore` ni
`AgentStore`: cada llamador de sus funciones de lectura-modificación-escritura está en un contexto
aislado por `@MainActor` (`Controller`, `Scheduler`, `Radar` y sus extensiones, o las clases de UI
de AppKit que ya corren en el hilo principal) y ninguna de esas funciones tiene un punto de
suspensión (`await`) entre su lectura y su escritura, así que no pueden intercalarse con otra
llamada al mismo store. Es distinto el caso de `FileRunStateRepository`: además de usarse desde
contextos `@MainActor`, lo usa `Telegram`, que lee y escribe el offset de chat desde colas en
segundo plano (`DispatchQueue.global` en `TelegramSending.swift`), un llamador real fuera del
actor principal, que es la razón de que ese store sí necesite su `NSLock`.

## Fuera de alcance

- No se tocó el resto de `EnginePolicy` ni otros horarios/cupos ya editables en Ajustes; solo se
  corrigió que `Controller` reciba el mismo refresco en caliente que ya recibía `Scheduler`.
- No se agregó lock a los stores de archivo que ya corren siempre en el mismo actor; se documenta
  explícitamente por qué no hacía falta en vez de agregarlo de forma preventiva.
- No se cambió el formato en disco de las verificaciones (`verificaciones/<batch>.json`): el merge
  ocurre en memoria antes de escribir, el esquema sigue siendo el mismo `ExecutionVerification`.
