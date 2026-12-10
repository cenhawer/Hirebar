# Spec 071: Fiabilidad de lotes — reglas de permisos, reintento de Chrome y límite de propuestas configurable

## Problema

Al revisar `workspace/lotes.json` y los `.log` de ejecuciones se encontraron tres causas raíz
recurrentes de lotes que no llegan a enviar ni postular nada:

1. **Permisos mal generados.** `ClaudeCLI.allowedTools`/`deniedWrites` generaban una regla
   `Write(./archivo)` por cada archivo protegido, además de la `Edit(./archivo)`. El CLI de Claude
   solo reconoce reglas de ruta en `Edit(path)` ("Edit rules cover all file-editing tools"); la
   regla `Write(path)` se ignoraba en cada corrida (warning repetido en los 200 `.log` revisados) y
   es sospechosa de bloqueos de envío sin motivo claro (caso Keppri).
2. **Sin aviso ni reintento cuando la extensión de Chrome no responde.** Si Claude in Chrome está
   desconectada, el propio modelo lo reporta como texto libre dentro del resumen normal del lote
   (mezclado con descartes reales); Hirebar no lo detecta, no avisa aparte y no reintenta: el lote
   queda `done` aunque no se revisó nada, y el usuario se entera horas después leyendo Telegram con
   calma.
3. **Límite de propuestas hardcodeado.** `instrucciones-freelance.md` tenía "Más de 30 propuestas:
   descártalo" como literal en el playbook, en contra de la regla propia del proyecto (ver
   `AGENTS.md` "Anti-patrones"): "Plazos, umbrales, listas de palabras o rutas... en configuración o
   datos, nunca como literal".

## Solución

1. `ClaudeCLI` ahora solo genera reglas de ruta `Edit(path)` (constante `pathWriteTool`), nunca
   `Write(path)`. El tool genérico `Write` (sin ruta) sigue en la lista de `tools` cuando el perfil
   lo permite; solo se quita el scoping por ruta inútil.
2. Marcador `BrowserAvailability.unavailableMarker` (`HIREBAR_BROWSER_UNAVAILABLE`): las
   instrucciones de freelance, empleo, portales (empleo y freelance) y redes le dicen al modelo que
   lo escriba como primera línea de su respuesta final cuando las herramientas de Chrome fallan o no
   responden desde el inicio del lote (no cuando piden login: eso ya tenía su propio manejo).
   `Controller.finished` detecta el marcador antes de procesar el resultado normal y llama a
   `handleBrowserUnavailable`:
   - Manda un aviso de Telegram aparte y explícito (⚠️), distinto del resumen normal.
   - Mientras no haya agotado `motor.json → corridas.reintentosNavegador` reintentos (3 por
     defecto: el intento original más 3 reencolados, 4 ejecuciones en total), reencola el mismo
     lote (mismos `items`, misma aprobación si la tenía) tras
     `corridas.recuperacionNavegadorMinutos` (5 por defecto) usando `Clock.after`. Si el lote ya no
     existe cuando el reintento se dispara (se borró o se canceló mientras esperaba), no reintenta y
     limpia el contador.
   - Al superar el límite, avisa que dejó de reintentar y pide revisar la extensión manualmente.
   - Si el lote tenía aprobación de ejecución (`profile.canAct`), libera el cupo del
     `ExecutionGuard` antes de reintentar; nada se marcó como enviado porque el modelo nunca llegó a
     abrir el navegador.
3. `EnginePolicy.Radars.FreelanceRadar.limitePropuestas` (nuevo campo en `motor.json`, 30 por
   defecto). `AgentPrompts` inyecta ese número en el mensaje del lote de freelance
   ("Límite de propuestas por proyecto: más de N..."); `instrucciones-freelance.md` ya no tiene el
   número fijo, solo remite al valor del mensaje.

## Fuera de alcance

- Preflight (comprobar la extensión antes de lanzar el lote completo): se prefirió detectar el
  fallo real dentro de la corrida y reintentar, que es más simple y no agrega una llamada extra a la
  IA por cada lote.
- Extender el marcador a seguimiento, prospección y publicación en LinkedIn: estos modos no
  aparecieron en los logs revisados con este problema; se puede repetir el mismo patrón después si
  hace falta.
- Exponer `limitePropuestas` ni los reintentos de Chrome en la UI de Ajustes: por ahora son solo de
  `motor.json`, igual que `proyectosPorLista` y el resto de `radares`.
