# Research: Hirebar cierra las pestañas de Chrome de un lote interrumpido

## Decisión 1: Chrome no expone "grupos de pestañas" por AppleScript

**Qué se investigó**: si Hirebar (app nativa, fuera de la extensión Claude in Chrome) puede pedirle
a Chrome, por AppleScript, cuáles pestañas pertenecen a qué grupo de color.

**Hallazgo** (verificado contra Chrome real):

```text
$ osascript -e 'tell application "Google Chrome" to get properties of tab 1 of window 1'
URL:chrome://newtab/, name:Nueva pestaña, loading:false, class:tab, id:1232663584
```

El diccionario de Chrome solo expone `windows` y `tabs` (cada `tab` con `id`, `URL`, `name`,
`loading`); no hay ninguna propiedad de grupo, color ni título de grupo. Los "grupos de pestañas"
que se ven en la interfaz (y que la extensión Claude in Chrome etiqueta como "Claude") son un
concepto de la extensión, no algo que Apple Events pueda leer o cerrar directamente.

**Decisión**: identificar las pestañas de un lote por descarte, no por grupo: una pestaña es "de
este lote" si (a) no existía en el snapshot tomado justo antes de lanzarlo y (b) su `URL` coincide
con un sitio permitido para ese lote (Decisión 3). Este trade-off y su riesgo remoto residual
(ver spec.md, Assumptions) fueron presentados a la persona y aceptados explícitamente antes de
seguir con este plan.

**Alternativas descartadas**:
- Cerrar la ventana completa que la extensión abrió: no hay forma de saber cuál ventana es, por la
  misma razón (sin identificador expuesto).
- Pedirle a la propia IA, dentro de sus instrucciones, que reporte los ids de pestaña que abrió:
  frágil (depende de que el proceso siga vivo para reportarlo, que es exactamente el problema que
  esta feature busca evitar) y fuera de alcance de esta spec (la IA ya tiene su propia instrucción
  de cerrar al terminar un lote normal; esta feature cubre el camino cuando eso no pasa).

## Decisión 2: Dónde vive el snapshot y el cierre

**Qué se investigó**: `ProcessAIRunner`/`ProcessRun` (`HirebarAI`) ya envuelve el ciclo de vida
completo del proceso `claude -p ...` (lanzamiento, terminación, `stop()` con `SIGTERM`/`SIGKILL`).
`Controller`/`ControllerRuns` (`HirebarApplication`) decide cuándo lanzar y cuándo detener un lote,
pero no toca `Process` ni `FileManager` directo (regla de `.claude/rules/swift.md`: Domain y
Application no hacen E/S directa).

**Decisión**:
- El snapshot de pestañas (antes de lanzar) y el cierre (al detener/recuperar) viven enteros en
  `HirebarAI`, detrás del puerto `AIRunner` que `HirebarApplication` ya consume.
- `AIRunRequest` gana un campo `allowedHosts: [String]?` que `Controller` calcula (ver Decisión 3)
  y pasa al lanzar; `ProcessAIRunner` lo guarda junto al snapshot para usarlo después, sin que
  `HirebarApplication` tenga que volver a calcularlo en el momento del cierre (que puede pasar
  mucho después, incluso tras un reinicio).
- El puerto `AIRunner` gana `cleanupBrowserTabs(runId: String)`, que `ProcessRun.stop()` llama
  automáticamente al detener un lote por timeout, y que `Controller.recoverInterrupted()` llama
  explícitamente para cada lote `running` que recupera tras un reinicio.
- El snapshot (ids de pestañas + sitios permitidos) se persiste en un archivo JSON junto a los
  demás archivos de un lote (`ejecuciones/<lote>.txt`, `.log`), para que sobreviva a un reinicio de
  Hirebar; se borra apenas el cierre corre (con éxito o sin nada que cerrar).

## Decisión 3: Cómo derivar los sitios permitidos por modo, sin hardcodear

**Qué se investigó**: qué dominios usa cada `Mode` durante un lote con Chrome, y si esa lista ya
existe como dato en algún lado del repo (`.claude/rules/swift.md`: "Plazos, umbrales, listas de
palabras y rutas en configuración o datos, nunca como literal").

**Hallazgo**:
- Contenido (`.linkedInDraft`, `.linkedInPublish`): los sitios son los de `NetworkCatalog`
  (`Resources/redes.json`), ya cargado — el host de la URL de `perfil` de cada red entrada (por
  ejemplo `linkedin.com`, `instagram.com`, `youtube.com`, `tiktok.com`).
- Portales (`.jobs`, `.freelance`, `.portalScanJobs`, `.portalScanFreelance`): los sitios son los
  de los portales activos de la persona (`CustomPortal.url`, vía `PortalRepository.active(for:)`),
  dato que la persona ya configuró en Ajustes.
- El resto de los modos que usan Chrome (`.social`, `.followUp`, `.followUpSend`, `.prospecting`,
  `.prospectingSend`, `.interviewPrep`) no tienen una lista de sitios cerrada y conocida de
  antemano: `.social` también hace búsqueda web abierta, `.prospectingSend` usa Gmail pero también
  cualquier página que la persona haya puesto como fuente, etc.

**Decisión**: `BrowserHosts.allowed(for:account:networks:portals:)` devuelve `[String]` para los
modos con lista conocida (contenido, portales) y `nil` para el resto. Cuando es `nil`, el filtro de
cierre se queda solo con "pestaña nueva desde que el lote empezó" (sin filtro de dominio) — ya
aceptado como parte del riesgo remoto descrito en spec.md. Ningún dominio se escribe a mano en el
código: todos salen de `NetworkCatalog`/`CustomPortal`, datos que la persona ya controla desde
Ajustes.

## Decisión 4: Qué pasa si Chrome no está abierto o ya no quedan pestañas que cerrar

**Hallazgo**: `osascript` contra una app que no corre devuelve error (status distinto de 0);
`Shell.run` ya traduce eso a `nil` sin lanzar.

**Decisión**: `ChromeTabs.list()` devuelve `[]` si Chrome no responde (en vez de propagar un
error), y el cierre simplemente no encuentra nada que coincida — cumple FR-005 sin manejo de error
explícito adicional.
