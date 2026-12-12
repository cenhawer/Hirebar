# Research: La publicación en LinkedIn asume perfil personal, no empresa

## 1. Dónde cambiar el comportamiento

**Decision**: Cambiar solo el valor `"perfil"` de la entrada `linkedin` en `Resources/redes.json`,
de `"https://www.linkedin.com/company/{usuario}"` a `"https://www.linkedin.com/in/{usuario}"`. No
se toca `NetworkCatalog.profileURL` (`NetworkCatalog.swift:66-71`): su regla "si el handle ya
contiene `/`, se usa tal cual" ya es exactamente el mecanismo que necesita User Story 2 (páginas de
empresa con URL completa), y ya está probada en `NetworkCatalogTests.swift:33` con
`linkedin.com/company/vm-software-solution`.

**Rationale**: El bug no está en la lógica de sustitución (que ya es correcta y ya distingue
"handle desnudo" de "URL completa"); está en qué plantilla se usa para el caso desnudo. Cambiar el
dato en vez del código es el cambio mínimo que satisface FR-001 y FR-002 sin tocar nada probado.

**Alternatives considered**:
- Agregar un campo `tipo: personal | empresa` a `NetworkAccount` o `ContentAccount`: rechazado por
  el spec (ver Assumptions) — innecesario mientras el mecanismo de URL completa siga cubriendo el
  caso de empresa, y evita un cambio de esquema con migración.
- Detectar "empresa" vs. "personal" automáticamente (p. ej. consultando LinkedIn): rechazado, fuera
  de alcance y Hirebar no automatiza sesiones de terceros para decidir esto (principio III/V).

## 2. Impacto en cuentas ya configuradas

**Decision**: Ninguna migración de datos. Las cuentas que ya tienen el handle de LinkedIn como URL
completa (caso empresa) no cambian de comportamiento. Las que tienen el handle como usuario
desnudo (como la cuenta "personal" de Cenhawer, handle `@cenhawer`) empiezan a resolver a
`/in/{usuario}` en la siguiente publicación, sin que la persona tenga que editar nada — aunque,
mientras este fix no esté desplegado, puede usar el atajo manual (handle = URL completa) ya
disponible hoy.

**Rationale**: El catálogo (`redes.json`) es un recurso de la app, no un archivo de datos de la
persona con `schemaVersion`; se actualiza con cada versión de Hirebar, no requiere migración.

## 3. Alcance de los tests

**Decision**: Agregar a `NetworkCatalogTests.swift` (o el archivo de test correspondiente) un caso
que decodifique el `redes.json` real (o un catálogo de prueba equivalente) y verifique:
- `profileURL(of: linkedin, handle: "cenhawer")` → `"https://www.linkedin.com/in/cenhawer"`.
- `profileURL(of: linkedin, handle: "@cenhawer")` → mismo resultado (el `@` ya se recorta hoy).
- El caso de empresa existente (`linkedin.com/company/...`) sigue pasando sin cambios.

**Rationale**: Mapea directo a SC-001/SC-002 y a los dos acceptance scenarios del spec; no agrega
infraestructura de test nueva, solo casos al archivo que ya prueba esta función.
