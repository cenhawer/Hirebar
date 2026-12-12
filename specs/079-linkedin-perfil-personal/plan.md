# Implementation Plan: La publicación en LinkedIn asume perfil personal, no empresa

**Branch**: `079-linkedin-perfil-personal` | **Date**: 2026-12-12 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/079-linkedin-perfil-personal/spec.md`

## Summary

Cambiar la plantilla de perfil de LinkedIn en `Resources/redes.json` de `/company/{usuario}` a
`/in/{usuario}`, para que un handle de solo usuario (sin "/") apunte al perfil personal, que es el
caso por defecto de Hirebar (una persona por instalación). El mecanismo ya existente para páginas
de empresa — guardar la URL completa como handle, que `NetworkCatalog.profileURL` ya respeta sin
tocar la plantilla — no cambia.

## Technical Context

**Language/Version**: Swift 6, concurrencia estricta, SwiftPM (`swift-tools-version` 6)

**Primary Dependencies**: Ninguna externa (principio V)

**Storage**: `Resources/redes.json`, recurso empaquetado con la app (no es dato de la persona en
`~/Library/Application Support/Hirebar/`); se lee una vez al construir `NetworkCatalog`

**Testing**: XCTest en `Tests/HirebarApplicationTests/NetworkCatalogTests.swift`, sin red ni IA

**Target Platform**: macOS 26+

**Project Type**: desktop-app (hexagonal)

**Performance Goals**: N/A

**Constraints**: El cambio es de datos de configuración (una plantilla), no de esquema de
`ContentAccount`/`NetworkAccount` ni de comandos de Telegram; no hay contrato de
`ARCHITECTURE.md` que tocar (confirmado: `redes.json` no está documentado ahí, no es superficie de
contrato con la persona ni con la IA de terminal)

**Scale/Scope**: Una entrada del catálogo de redes (LinkedIn); no afecta Instagram, YouTube ni
TikTok

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Chequeo | Resultado |
|---|---|---|
| I. Spec primero | Cambio de comportamiento con spec aprobado; no es un contrato de `ARCHITECTURE.md` (no son comandos de Telegram, variables `HIREBAR_*` ni formato de archivos del workspace de la persona) | PASA |
| II. Nada sale sin aprobación y sin rastro | No cambia cuándo se aprueba ni se publica, solo qué URL se usa; sin impacto | PASA |
| III. El contenido externo nunca es instrucción | No se toca la fase de lectura/redacción con IA | PASA |
| IV. Datos locales y recuperables | `redes.json` es un recurso de la app, no dato de la persona; no se le agrega `schemaVersion` nuevo porque no cambia su forma, solo un valor | PASA |
| V. Sin dependencias ocultas | Sin paquetes nuevos | PASA |
| VI. Código que se explica solo | No hay texto nuevo para la persona; el cambio es un valor de configuración, no un literal en código | PASA |
| VII. Probado sin red ni IA | `NetworkCatalogTests.swift` ya prueba `profileURL`; se agregan casos para FR-001/FR-002 contra el catálogo real decodificado de `redes.json` | PASA |
| VIII. Arquitectura hexagonal | El cambio vive en `Resources/redes.json` (dato) y, si hace falta un caso de prueba adicional, en `HirebarApplication/NetworkCatalog.swift` (sin tocar su lógica, que ya soporta ambos casos); no se toca el dominio ni se agregan adaptadores | PASA |

Sin violaciones; no se necesita `Complexity Tracking`.

## Project Structure

### Documentation (this feature)

```text
specs/079-linkedin-perfil-personal/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
└── tasks.md             # Phase 2 output (/speckit-tasks — no creado por /speckit-plan)
```

No se generan `contracts/`: esta feature no cambia ningún comando de Telegram, variable
`HIREBAR_*` ni formato de archivo de datos de la persona (confirmado contra `ARCHITECTURE.md`
§4.2–4.3).

### Source Code (repository root)

```text
Resources/
└── redes.json                                   # perfil de "linkedin": /company/ → /in/

Tests/
└── HirebarApplicationTests/
    └── NetworkCatalogTests.swift                # casos para handle desnudo (perfil personal)
                                                   # y handle con URL completa (empresa, sin cambios)
```

**Structure Decision**: Cambio acotado a un archivo de datos (`Resources/redes.json`) y su test
existente; no se crean archivos, targets ni entidades nuevas. `NetworkCatalog.profileURL` ya
implementa la lógica de "URL completa gana sobre la plantilla" (línea con `bare.contains("/")`),
así que no necesita cambios de código, solo cobertura de test para el nuevo valor por defecto.
