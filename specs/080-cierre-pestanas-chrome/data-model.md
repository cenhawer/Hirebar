# Data Model: Hirebar cierra las pestañas de Chrome de un lote interrumpido

No se agrega ni cambia ninguna entidad de `HirebarDomain`. Todo lo nuevo es estado técnico efímero
dentro de `HirebarApplication`/`HirebarAI`.

## `AIRunRequest` (existente, `HirebarApplication`)

Gana un campo:

- `allowedHosts: [String]?` — los hosts (por ejemplo `linkedin.com`) donde ese lote tiene permitido
  tener pestañas abiertas, calculados por `Controller` antes de lanzar. `nil` cuando el modo no
  tiene una lista conocida (ver research.md, Decisión 3); en ese caso el cierre solo filtra por
  "pestaña nueva desde que el lote empezó".

## Snapshot de pestañas previas (nuevo, archivo, solo dentro de `HirebarAI`)

Un archivo JSON por lote que usa Chrome, junto a `ejecuciones/<lote>.txt`/`.log`:
`ejecuciones/<lote>.pestanas-previas.json`.

```json
{
  "tabIds": [1232663584, 1232663590],
  "allowedHosts": ["linkedin.com", "instagram.com"]
}
```

- `tabIds`: ids de las pestañas de Chrome que ya existían justo antes de lanzar este lote.
- `allowedHosts`: copia de `AIRunRequest.allowedHosts` en el momento del lanzamiento, para no
  depender de que `HirebarApplication` vuelva a calcularlo después (puede ser tras un reinicio).

Ciclo de vida:
1. Se escribe en `ProcessAIRunner.start(...)`, solo si `request.browser == true`.
2. Se lee y se borra en `cleanupBrowserTabs(runId:)`, llamado por `ProcessRun.stop()` (timeout) o
   por `Controller.recoverInterrupted()` (tras un reinicio).
3. Si no existe (el lote no usó Chrome, o ya se limpió antes), `cleanupBrowserTabs` no hace nada.

No se guarda en `lotes.json` (`Batch`) ni en ningún archivo que la persona vea o edite: es un
detalle del adaptador `HirebarAI`, equivalente a los archivos de salida/log que ya existen por
lote.
