# Spec 065: Editor de perfil de búsqueda (perfil-busqueda.json)

## Problema

`search-profile.json` (basado en `Resources/perfil-busqueda.json`) controla todo lo que
`JobScreener`/`FreelanceRadar`/`JobRadar` usan para filtrar: ciudad, salario mínimo, stack
propio/bloqueado, frases de remoto/híbrido, queries por portal. ~40 campos, la mayoría listas de
palabras. No existe ninguna UI: solo se edita yendo al Finder.

## Solución

Se decidió (con el usuario) no construir un formulario por cada una de las ~40 listas —
desproporcionado para algo que se ajusta pocas veces. En vez de eso, Ajustes → Perfil de
búsqueda muestra el JSON completo (`effectiveSearch().encoded()`) en un editor de texto
monoespaciado dentro de la misma ventana de Ajustes, con botón "Restaurar valores por defecto".

Al guardar, el texto se valida con `SearchProfile.decode` antes de escribir nada; si no es JSON
válido, se avisa y no se aplica. `SearchProfileStore` gana `save(_:over:)`, que valida y escribe
a `Paths.searchProfile`. `ProfileRepository` gana `defaultSearchProfile()` (para "Restaurar") y
`saveSearchProfile(_:)`.

## Criterios de aceptación

- SC-001: Ajustes → Perfil de búsqueda muestra el JSON efectivo actual.
- SC-002: Guardar con JSON inválido avisa y no toca el archivo existente.
- SC-003: Guardar con JSON válido escribe `search-profile.json` y el siguiente `load` lo ve.
- SC-004: "Restaurar valores por defecto" repone el JSON bundled sin guardar todavía (el usuario
  confirma con "Guardar").

## Fuera de alcance

Formularios dedicados por campo; la desconexión entre `perfil.json.preferences.modality` (texto
libre) y `search-profile.json.jobs.screening.fullyRemote/remoteHints` (lo que de verdad filtra)
sigue así — se documenta pero no se resuelve aquí.
