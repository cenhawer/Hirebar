# Implementation Plan: Hirebar cierra las pestañas de Chrome de un lote interrumpido

**Branch**: `080-cierre-pestanas-chrome` | **Date**: 2026-12-12 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/080-cierre-pestanas-chrome/spec.md`

## Summary

Hoy, el cierre de las pestañas de Chrome que abre un lote de la IA depende por completo de que el
proceso `claude -p --chrome ...` llegue vivo hasta el final de sus propias instrucciones de texto.
Cuando Hirebar mata ese proceso (se pasó de 1 hora) o lo pierde (la app se cayó a mitad de un
lote), las pestañas quedan huérfanas para siempre. Esta feature mueve ese cierre a código: antes
de lanzar un lote que usa Chrome, `HirebarAI` guarda qué pestañas ya existían; al detener un lote
por timeout o al recuperarlo tras un reinicio, compara contra las pestañas de ese momento y cierra
solo las que (a) aparecieron después de que el lote empezó y (b) coinciden con los sitios que ese
lote tiene permitido usar, cuando esa lista de sitios se puede derivar de datos ya existentes
(catálogo de redes, portales configurados); si el modo no tiene una lista de sitios conocida, basta
con que la pestaña sea nueva.

## Technical Context

**Language/Version**: Swift 6, concurrencia estricta, SwiftPM (`swift-tools-version` 6)

**Primary Dependencies**: Ninguna externa (principio V); el cierre de pestañas usa `osascript`
(AppleScript) contra la app Google Chrome, ya presente en macOS — no es una dependencia del
paquete

**Storage**: Un archivo nuevo por lote con Chrome, `ejecuciones/<lote>.pestanas-previas.json`
(ids de pestañas que ya existían antes de lanzar ese lote), en el mismo directorio donde
`ProcessAIRunner` ya guarda la salida y el log de cada lote; se borra en cuanto el lote termina o
se limpia

**Testing**: XCTest; el puerto `AIRunner` gana un método nuevo que se prueba con un doble de
prueba (no se ejecuta `osascript` real en los tests); el cálculo de "sitios permitidos por modo"
se prueba en `HirebarApplicationTests` contra el catálogo de redes y los portales de prueba

**Target Platform**: macOS 26+, app de barra de menú

**Project Type**: desktop-app (hexagonal, targets de SwiftPM)

**Performance Goals**: N/A (una comparación de a lo sumo unas pocas decenas de pestañas, una vez
por lote detenido)

**Constraints**: Cero comentarios en código; sin hardcodear listas de dominios cuando se puedan
derivar de datos ya existentes (catálogo de redes, portales); `osascript` corre en segundo plano,
nunca bloquea la interfaz; si Chrome no está abierto o la pestaña ya no existe, no debe fallar ni
avisar de un error a la persona (FR-005)

**Scale/Scope**: Una persona por instalación; como mucho un puñado de pestañas por lote

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Chequeo | Resultado |
|---|---|---|
| I. Spec primero | No cambia ningún comando de Telegram ni formato de archivo del workspace visible para la persona; no hace falta tocar `ARCHITECTURE.md` | PASA |
| II. Nada sale sin aprobación y sin rastro | No cambia nada sobre qué se aprueba o se publica; solo limpia pestañas de un proceso ya detenido | PASA |
| III. El contenido externo nunca es instrucción | El cierre de pestañas no lee ni interpreta contenido de las páginas, solo su URL y su id | PASA |
| IV. Datos locales y recuperables | El snapshot de pestañas se guarda junto a los demás archivos de un lote (`ejecuciones/`), se borra al terminar; no es dato de negocio, es estado técnico efímero | PASA |
| V. Sin dependencias ocultas | Sin paquetes nuevos; `osascript` es parte de macOS | PASA |
| VI. Código que se explica solo | Los sitios permitidos por modo se derivan de `NetworkCatalog`/`CustomPortal` ya cargados, nunca una lista de dominios escrita a mano en el código | PASA (ver research.md, Decisión 3) |
| VII. Probado sin red ni IA | El puerto `AIRunner` se prueba con un doble; ningún test llama a `osascript` ni a Chrome real | PASA |
| VIII. Arquitectura hexagonal | El cierre de pestañas vive en `HirebarAI` (adaptador que ya envuelve el proceso de la IA); `HirebarApplication` solo decide y pasa qué sitios están permitidos, sin tocar `Process`/`osascript` directamente | PASA |

Sin violaciones; no se necesita la tabla de `Complexity Tracking`.

## Project Structure

### Documentation (this feature)

```text
specs/080-cierre-pestanas-chrome/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md             # Phase 2 output (/speckit-tasks — no creado por /speckit-plan)
```

### Source Code (repository root)

```text
Sources/
├── HirebarApplication/
│   ├── Repositories.swift        # protocolo AIRunner: nuevo método cleanupBrowserTabs(runId:allowedHosts:)
│   ├── Models.swift (o AIRunRequest.swift existente)  # AIRunRequest gana el campo allowedHosts: [String]?
│   ├── BrowserHosts.swift        # nuevo: deriva los sitios permitidos de un Mode/cuenta a partir de NetworkCatalog/portales
│   ├── ControllerRuns.swift      # launch(): calcula allowedHosts antes de aiRunner.start(...)
│   └── Controller.swift          # recoverInterrupted(): llama a cleanupBrowserTabs para cada lote running recuperado
├── HirebarAI/
│   ├── ChromeTabs.swift          # nuevo: enumerar/cerrar pestañas de Chrome vía osascript (Shell.run)
│   └── ProcessAIRunner.swift     # snapshot antes de lanzar; cleanupBrowserTabs real; ProcessRun.stop() también limpia

Tests/
├── HirebarApplicationTests/
│   └── BrowserHostsTests.swift   # nuevo
└── HirebarUseCaseTests/
    └── (doble de AIRunner existente gana cleanupBrowserTabs, se verifica que se llama)
```

**Structure Decision**: Se reutiliza el target `HirebarAI` (ya envuelve `Process`/`Shell.run` para
el proceso de la IA) para todo lo que toca `osascript`/Chrome; `HirebarApplication` gana solo la
política de "qué sitios están permitidos", sin tocar mecanismo. No se crea ningún target nuevo.
