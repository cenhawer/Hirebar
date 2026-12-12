# Research: Botones de aprobación al publicar contenido

## 1. Mecanismo de botones a reutilizar

**Decision**: Reutilizar el mecanismo de botones ya existente: `ChatButtons` (`[[(texto, callback)]]`),
`ChatChannel.send(text, chatId:, buttons:)` y el `CommandParser` (cuando `isButton` es `true`, el
callback `verbo:argumento` se separa en `verb` y `argument` antes de buscar el verbo en
`comandos.json`). No se construye infraestructura nueva de botones.

**Rationale**: Es exactamente el patrón ya usado por "auto si/no" (`autoon:<agentes>` /
`autocancel:<agentes>`, `Sources/HirebarApplication/AgentCommands.swift:90-92`) y por la
aprobación de listas (`si:<batchId>` / `no:<batchId>`). Cero código nuevo de transporte.

**Alternatives considered**: Generalizar la aprobación de listas (`approve()`/`Batch.pending`)
para que una publicación de contenido sea también un `Batch` pendiente. Rechazado: `approve()`
reejecuta la IA sobre `batch.items` (pensado para postulaciones/propuestas); una publicación ya
lista no tiene "items" que reprocesar, solo necesita disparar `runScheduled(.linkedInPublish, ...)`
una vez. Forzar ese flujo generalista sería más complejo que dos verbos de botón dedicados.

## 2. Verbos y destino de los dos botones nuevos

**Decision**: Dos verbos de botón nuevos en `Resources/comandos.json`, cada uno con un
`CommandKind` propio:

- `publicasi:<accountId>` → aprueba y publica esa cuenta (equivalente a FR-002).
- `publicano:<accountId>` → no publica esa cuenta (equivalente a FR-003, mismo resultado que
  "post \<cuenta\> salta").

Ambos manejadores reciben el `accountId` directo del callback y llaman a las mismas funciones que
ya usa el comando de texto "publica" (`runScheduled(.linkedInPublish, manual: true, account:)`) o
"post salta", **sin pasar por la detección de palabras de red** que usa `retryPublish`. Esto evita
por diseño la ambigüedad de FR-006 en el camino del botón: el botón nunca puede confundirse con un
reintento porque no analiza texto libre.

**Rationale**: Mismo patrón que `autoon`/`autocancel` (verbo dedicado + argumento = identificador).
Mantener el camino de texto ("publica", "publica \<red\>") intacto para quien prefiera escribirlo
(FR-005), resuelto por separado en la decisión 4.

**Alternatives considered**: Reutilizar los verbos existentes `si`/`no` con el batch del lote de
preparación (`linkedin-borrador`) como argumento. Rechazado: ese lote ya está en estado `hecho`
cuando se pregunta "¿Lo subo?" (la preparación ya terminó); no hay un `Batch` en estado `pendiente`
que represente "publicación por aprobar", y crear uno solo para esto duplicaría el modelo de
`ContentAccount.autoPublish` que ya existe como fuente de verdad de la cuenta.

## 3. Chat de destino del aviso con botones

**Decision**: `askPerson` gana un parámetro `to: ChatDestination = .work` (mismo patrón que
`reply(to:)`), para poder mandar el aviso con botones al mismo chat donde esa cuenta ya recibe el
resto de su flujo de preparación: `ControllerResults.sendSlides` (carrusel de imágenes) sigue
preguntando en el chat de trabajo, como ya hace hoy con el texto; `VoicedVideo.finishPreparation`
(video narrado) sigue preguntando en el chat de redes, como ya hace hoy. Ningún aviso cambia de
chat; solo cambia de texto-con-respuesta-escrita a texto-con-botones.

**Rationale**: Evita introducir un cambio de chat no pedido por la spec; cada camino de contenido
(carrusel vs. video narrado) ya tiene un chat consistente hoy y esta feature no lo toca.

**Alternatives considered**: Mandar siempre al chat de redes. Rechazado: cambiaría dónde llega el
aviso del carrusel hoy (chat de trabajo) sin que la spec lo pida; fuera de alcance (ver
Assumptions del spec).

## 4. Desambiguar "aprobar pendiente" de "reintentar" en el comando de texto

**Decision**: En `Commands.performContent`, el caso `.publish` resuelve primero si existe una
publicación pendiente de aprobar para la cuenta identificada (misma resolución que ya usa
`draftAccount`: por nombre de cuenta si se menciona uno, o la única cuenta con algo pendiente si
no). Si existe, aprueba esa cuenta directamente — **sin mirar si la frase menciona una red** — y
solo si no hay ninguna publicación pendiente para esa cuenta cae al camino actual de
`retryPublish` (que sigue activándose por palabra de red, para el caso de reintento real).

**Rationale**: Implementa la Clarification ya resuelta en el spec (Opción A): la presencia de una
publicación pendiente para la cuenta identificada tiene prioridad total sobre la detección de
palabra de red.

## 5. Chat de respuesta del comando de reintento

**Decision**: `RetryPublish.retryPublish` deja de usar `reply(to: .social, ...)` fijo; recibe el
`destination` con el que ya se invocó `performContent` (el mismo chat de origen del comando) y
responde ahí, igual que ya hace el camino de aprobación directa (`draftAccount`/`reply(to:
destination, ...)` en `Commands.swift:134-138`).

**Rationale**: Resuelve FR-008/SC-003 sin introducir un parámetro nuevo — `destination` ya llega
hasta `performContent`, solo falta pasarlo a `retryPublish` en vez de ignorarlo.
