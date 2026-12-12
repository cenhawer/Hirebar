# Data Model: La publicación en LinkedIn asume perfil personal, no empresa

Sin entidades nuevas ni cambios de esquema.

## NetworkCatalog.Entry (sin cambios de forma, cambia un valor)

- `perfil` de la entrada `linkedin` en `Resources/redes.json`: de
  `"https://www.linkedin.com/company/{usuario}"` a `"https://www.linkedin.com/in/{usuario}"`.
- El resto de los campos de esa entrada (`formatos`, `formatosOpcionales`, `ayudaBorrar`) no
  cambian.
- Las entradas de `instagram`, `youtube` y `tiktok` no cambian.

## NetworkAccount / ContentAccount (sin cambios)

- `handle: String` sigue siendo el mismo tipo; sigue aceptando tanto un usuario desnudo como una
  URL completa, igual que hoy.
