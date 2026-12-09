# Tareas: Spec 071

- [x] `ClaudeCLI`: quitar las reglas `Write(path)` inútiles de `allowedTools`/`deniedWrites`, dejar
  solo `Edit(path)`.
- [x] Actualizar `EngineProfileTests` a las reglas esperadas (`Edit(path)` en vez de `Write(path)`).
- [x] `EnginePolicy`: agregar `corridas.reintentosNavegador` y `corridas.recuperacionNavegadorMinutos`
  (+ `browserRetryDelay`), y `radares.freelance.limitePropuestas`; validar en `positiveValues`.
- [x] `motor.json` (plantilla y datos en vivo del usuario): agregar los tres campos nuevos.
- [x] `BrowserAvailability`: marcador `HIREBAR_BROWSER_UNAVAILABLE` + `isUnavailable`.
- [x] `Controller.finished`/`handleBrowserUnavailable`: detectar el marcador, avisar aparte,
  reintentar con backoff hasta el máximo configurado, liberar el cupo de ejecución si aplica.
- [x] Tests `BrowserAvailabilityRetryTests`: reintento automático tras el delay configurado; se
  rinde y avisa tras agotar los intentos.
- [x] `AgentPrompts`: inyectar `policy.radares.freelance.limitePropuestas` en el mensaje del lote de
  freelance.
- [x] `instrucciones-freelance.md`: quitar el "30" literal, remitir al límite del mensaje.
- [x] `instrucciones-freelance.md`, `instrucciones-empleo.md`, `instrucciones-portales-empleo.md`,
  `instrucciones-portales-freelance.md`, `instrucciones-redes.md`: agregar la instrucción del
  marcador de Chrome no disponible (plantilla en `Resources/inicial/` y archivos en vivo del
  usuario).
- [x] `swift build`, `swift test` (suite completa) y `scripts/lint.sh origin/develop` en verde.
