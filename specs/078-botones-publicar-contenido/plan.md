# Implementation Plan: Botones de aprobación al publicar contenido

**Branch**: `078-botones-publicar-contenido` | **Date**: 2026-12-12 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/078-botones-publicar-contenido/spec.md`

## Summary

Cambiar la pregunta de texto "¿Lo subo?" por botones de Telegram (Sí/No) cuando una cuenta de
contenido tiene "Publicar solo" apagado, reutilizando el mecanismo de botones ya existente
(`ChatChannel.send(..., buttons:)`, callback `verbo:argumento`) en vez de duplicar infraestructura.
De paso, corregir el bug activo: el comando de texto "publica" deja de confundirse con el comando
de reintento ("publica \<red\>") cuando hay una publicación pendiente de aprobar, y las respuestas
del comando de reintento se mandan al chat de origen en vez de siempre al de redes.

## Technical Context

**Language/Version**: Swift 6, concurrencia estricta, SwiftPM (`swift-tools-version` 6)

**Primary Dependencies**: Ninguna externa (regla de la constitución, principio V); solo librería
estándar y Foundation

**Storage**: Archivos JSON del workspace vía `HirebarStorage` (`lotes.json` para `Batch`,
`contenido/cuentas.json` para `ContentAccount`); sin cambios de esquema en esta feature

**Testing**: XCTest en `Tests/HirebarApplicationTests`, contra puertos con dobles de prueba
(`ChatChannel`/`Notifier` de prueba), sin red ni Telegram real

**Target Platform**: macOS 26+, app de barra de menú

**Project Type**: desktop-app (hexagonal, targets de SwiftPM)

**Performance Goals**: N/A (no es una ruta de alto volumen; un botón por publicación pendiente)

**Constraints**: Cero comentarios en código; todo texto para la persona en String Catalog; el
cambio de comando de Telegram se documenta primero en `ARCHITECTURE.md` §4.2 (principio I)

**Scale/Scope**: Una persona por instalación; como mucho unas pocas cuentas de contenido con
publicación pendiente a la vez

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Chequeo | Resultado |
|---|---|---|
| I. Spec primero | Cambia un comando de Telegram (contrato) → se actualiza `ARCHITECTURE.md` §4.2 en Phase 1, antes del código | PASA (ver `contracts/telegram-commands.md`) |
| II. Nada sale sin aprobación y sin rastro | El botón es una forma más de aprobar explícitamente; "Publicar solo" sigue siendo el único atajo sin aprobación y no cambia | PASA |
| III. El contenido externo nunca es instrucción | No se toca la fase de lectura/redacción con IA; solo la confirmación posterior | PASA |
| IV. Datos locales y recuperables | No se agregan campos nuevos a los archivos de datos; `Batch` y `ContentAccount` no cambian de forma | PASA |
| V. Sin dependencias ocultas | No se agrega ningún paquete | PASA |
| VI. Código que se explica solo | Textos nuevos de los botones ("Sí, publicar", "No") van a String Catalog, no literales | PASA (tarea explícita en `tasks.md`) |
| VII. Probado sin red ni IA | Cada FR-### tiene escenario Given/When/Then mapeado a un test con dobles de `ChatChannel`/`Notifier` | PASA |
| VIII. Arquitectura hexagonal | El cambio vive en `HirebarApplication` (casos de uso que ya existen: `ControllerResults`, `VoicedVideo`, `ContentCommands`, `Commands`, `RetryPublish`); no se toca `HirebarDomain` ni se agregan adaptadores nuevos | PASA |

Sin violaciones; no se necesita la tabla de `Complexity Tracking`.

## Project Structure

### Documentation (this feature)

```text
specs/078-botones-publicar-contenido/
├── plan.md
├── research.md
├── data-model.md
├── contracts/
│   └── telegram-commands.md
├── quickstart.md
└── tasks.md             # Phase 2 output (/speckit-tasks — no creado por /speckit-plan)
```

### Source Code (repository root)

Proyecto Swift hexagonal existente (sin estructura nueva; se listan los archivos reales que toca
esta feature):

```text
Sources/
├── HirebarApplication/
│   ├── Commands.swift            # performContent: separar "aprobar pendiente" de retryPublish
│   ├── ContentCommands.swift     # draftAccount; nuevo manejador de botón sí/no
│   ├── ControllerResults.swift   # sendSlides: ask con botones en vez de solo texto
│   ├── VoicedVideo.swift         # finishPreparation: ask con botones en vez de solo texto
│   ├── RetryPublish.swift        # responder al chat de origen, no siempre a .social
│   └── Controller.swift          # askPerson con destino explícito (si falta ese overload)
└── HirebarDomain/                # sin cambios: ContentAccount y Batch no cambian de forma

Tests/
└── HirebarApplicationTests/
    ├── ContentCommandsTests.swift   # o el archivo existente equivalente
    ├── RetryPublishTests.swift
    └── CommandsTests.swift

ARCHITECTURE.md                      # §4.2, tabla de comandos de Telegram
Resources/comandos.json              # si se agrega un verbo de botón nuevo (ver research.md)
```

**Structure Decision**: Se reutilizan los targets hexagonales existentes
(`HirebarApplication`→`HirebarTelegram` vía el puerto `ChatChannel`); no se crea ningún target,
adaptador ni entidad de dominio nuevos. Todo el cambio de comportamiento vive en los casos de uso
de `HirebarApplication` que ya orquestan esta conversación.
