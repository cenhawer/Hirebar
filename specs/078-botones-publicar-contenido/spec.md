# Feature Specification: Botones de aprobación al publicar contenido

**Feature Branch**: `078-botones-publicar-contenido`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "Publicar en LinkedIn con botones de Telegram: cuando una cuenta de
contenido tiene 'Publicar solo' (autoPublish) apagado, la pregunta '¿Lo subo?' debe mostrarse con
botones Sí/No en Telegram (igual que el flujo de aprobación de postulaciones), en vez de pedir que
el usuario escriba el texto 'publica'. Si 'Publicar solo' está prendido, se publica directo sin
preguntar (esto ya funciona). Además, separar la intención de 'publicar el borrador pendiente por
primera vez' de 'volver a publicar/reintentar solo en ciertas redes' (comando 'publica <red>'),
porque hoy comparten detección por palabra de red y eso hace que escribir 'publica en linkedin'
(mencionando el nombre de una red) se interprete como reintento en vez de publicación normal,
fallando silenciosamente cuando no hay publicación previa que reintentar. También corregir que las
respuestas de reintento (retryPublish) se envíen siempre al chat de 'redes' (.social) sin importar
en qué chat se originó el comando."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Aprobar la publicación con un botón (Priority: P1)

Cenhawer tiene una cuenta de contenido con "Publicar solo" apagado. Hirebar termina de preparar
una publicación (carrusel o video) y le avisa por Telegram. En vez de tener que escribir
"publica" de memoria, la persona quiere ver botones "Sí, publicar" / "No" como ya ocurre en el
aviso de postulaciones, y con un tap confirmar que se suba.

**Why this priority**: Es la causa directa del incidente reportado: escribir texto libre para
confirmar es frágil (ambigüedad con el comando de reintento) y menos cómodo que un botón. Resolver
esto es el valor principal de la feature.

**Independent Test**: Con una cuenta sin "Publicar solo", al terminar de preparar una publicación,
el mensaje de Telegram trae un botón "Sí, publicar"; tocarlo sube la publicación sin que la
persona escriba nada.

**Acceptance Scenarios**:

1. **Given** una cuenta de contenido con "Publicar solo" apagado y una publicación recién
   preparada, **When** Hirebar manda el aviso "¿Lo subo?", **Then** el mensaje de Telegram incluye
   un botón para aprobar y uno para no publicar, sin pedir que se escriba texto.
2. **Given** ese aviso con botones, **When** la persona toca "Sí, publicar", **Then** Hirebar
   publica esa cuenta igual que si hubiera escrito "publica".
3. **Given** ese aviso con botones, **When** la persona toca "No", **Then** Hirebar no publica y
   responde confirmando que no lo subió, igual que hoy responde a "post salta".

---

### User Story 2 - Publicación automática sin preguntar (Priority: P2)

Cenhawer tiene una cuenta con "Publicar solo" prendido. Cuando Hirebar termina de preparar esa
publicación, no debe preguntar nada ni mostrar botones: debe subirla directo y avisar con los
enlaces, como ya sucede hoy.

**Why this priority**: Es el comportamiento que ya existe y que esta feature no debe romper al
introducir los botones; se declara como historia para que quede cubierto por un test explícito.

**Independent Test**: Con una cuenta con "Publicar solo" prendido, al terminar de preparar la
publicación no aparece ningún botón ni pregunta; el siguiente aviso de Telegram ya es la
confirmación de publicado.

**Acceptance Scenarios**:

1. **Given** una cuenta de contenido con "Publicar solo" prendido, **When** Hirebar termina de
   preparar una publicación, **Then** no se manda ningún botón ni se pregunta "¿Lo subo?"; se
   publica directo.

---

### User Story 3 - Decir "publica" por texto sigue funcionando (Priority: P3)

Alguien que prefiera responder por texto en vez de tocar el botón debe poder seguir escribiendo
"publica" (o "publica <cuenta>" si tiene varias) y que funcione igual que hoy.

**Why this priority**: Evita que el botón sea la única vía y mantiene compatibilidad con el hábito
actual; menor prioridad porque no es la queja original, solo no debe perderse.

**Independent Test**: Con el aviso con botones ya enviado, escribir "publica" en el mismo chat
publica la cuenta sin tocar el botón.

**Acceptance Scenarios**:

1. **Given** el aviso "¿Lo subo?" con botones ya enviado, **When** la persona escribe "publica" en
   vez de tocar el botón, **Then** Hirebar publica igual.

---

### User Story 4 - "Publica en \<red\>" ya no se confunde con la primera publicación (Priority: P1)

Cuando alguien escribe "publica" mencionando el nombre de una red (p. ej. "publica en linkedin")
queriendo decir simplemente "sube la publicación pendiente", Hirebar no debe interpretarlo como el
comando de reintento ("vuelve a subir la última publicación solo en esas redes"), que falla en
silencio si no hay una publicación previa que reintentar.

**Why this priority**: Es el bug reportado que dejó a la persona sin ninguna respuesta visible en
el chat donde escribió. P1 porque es un defecto activo, no solo una mejora de UX.

**Independent Test**: Con una publicación pendiente de aprobación (sin publicación previa en esa
cuenta) y sin tocar el botón, escribir "publica en linkedin" (o cualquier frase de aprobación que
mencione una red ya cubierta por la cuenta) publica la cuenta pendiente, no intenta "reintentar".

**Acceptance Scenarios**:

1. **Given** una publicación pendiente de aprobación y ninguna publicación previa en esa cuenta,
   **When** la persona escribe "publica en linkedin", **Then** Hirebar publica la cuenta pendiente
   (mismo resultado que escribir "publica" solo).
2. **Given** una publicación ya subida antes y la persona quiere volver a subirla solo en una red
   puntual, **When** escribe "publica \<red\>" sin que haya una publicación pendiente de aprobar,
   **Then** Hirebar sigue reintentando esa publicación anterior en esa red, como hoy.

---

### User Story 5 - El aviso de reintento responde en el chat donde se escribió (Priority: P2)

Cuando el comando de reintento sí aplica (User Story 4, escenario 2) y no encuentra nada que
reintentar, el mensaje de "no encontré la última publicación" debe aparecer en el mismo chat de
Telegram donde la persona escribió el comando, no siempre en el chat de "redes".

**Why this priority**: Es la segunda causa del incidente: aunque el comando se procesara, la
respuesta podía llegar a un chat que la persona no estaba mirando. P2 porque solo se nota cuando
el reintento falla.

**Independent Test**: Escribir un comando de reintento desde el chat de trabajo que no encuentra
nada que reintentar; la respuesta de error llega al chat de trabajo, no al de redes.

**Acceptance Scenarios**:

1. **Given** un comando de reintento escrito desde el chat de trabajo, **When** Hirebar no
   encuentra publicación previa que reintentar, **Then** el mensaje de error se manda al chat de
   trabajo.
2. **Given** el mismo comando escrito desde el chat de redes, **When** ocurre lo mismo, **Then**
   el mensaje de error se manda al chat de redes.

### Edge Cases

- ¿Qué pasa si la persona toca el botón "Sí, publicar" pero mientras tanto ya escribió "publica"
  por texto (o viceversa)? Debe comportarse como el resto de las aprobaciones por botón de
  Hirebar hoy: la primera confirmación que llegue se procesa y la segunda no duplica la
  publicación.
- ¿Qué pasa si la cuenta tiene más de una publicación pendiente a la vez (varias cuentas de
  contenido)? Cada aviso lleva su propio botón atado a esa cuenta/lote, igual que cada lista de
  postulaciones tiene su propio botón.
- ¿Qué pasa si Telegram no confirma la entrega del mensaje con botones (sin red, token inválido)?
  Mismo comportamiento ya definido para otros avisos con botones: sin confirmación de entrega no
  se asume aprobado ni descartado automáticamente.
- ¿Qué pasa si la persona quiere cambiar el texto o saltar la publicación en vez de aprobarla?
  Sigue pudiendo hacerlo por texto ("post cambia <qué>", "post salta"); el botón "No" solo cubre
  el caso de no publicar, no el de pedir un cambio (ver Clarifications).
- ¿Qué pasa si una cuenta tiene una publicación pendiente de aprobar y además una publicación
  previa ya subida, y la persona escribe "publica \<red\>" mencionando una red que no es de esa
  cuenta? Se aprueba igual la publicación pendiente de esa cuenta; no se interpreta como reintento
  aunque la red no coincida con las habilitadas (ver Clarifications).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Cuando una cuenta de contenido tiene "Publicar solo" apagado y Hirebar termina de
  preparar una publicación, el aviso "¿Lo subo?" en Telegram MUST incluir un botón para aprobar
  la publicación y un botón para no publicarla, en vez de depender solo de que la persona escriba
  "publica".
- **FR-002**: Al tocar el botón de aprobar, Hirebar MUST publicar esa cuenta con el mismo
  resultado que si la persona hubiera escrito "publica" (mismas redes habilitadas, mismo texto e
  imágenes/video ya preparados).
- **FR-003**: Al tocar el botón de no publicar, Hirebar MUST comportarse igual que el comando de
  texto "post salta" hoy (no publica, lo confirma, y deja claro cómo volver a armar una
  publicación).
- **FR-004**: Cuando una cuenta de contenido tiene "Publicar solo" prendido, Hirebar MUST seguir
  publicando directo al terminar de prepararla, sin mostrar botones ni preguntar.
- **FR-005**: El comando de texto "publica" (y "publica \<cuenta\>" cuando hay varias) MUST seguir
  funcionando igual que hoy, en paralelo al botón.
- **FR-006**: Hirebar MUST distinguir "aprobar la publicación pendiente" de "reintentar una
  publicación anterior solo en ciertas redes" sin depender únicamente de que la frase mencione el
  nombre de una red: si hay una publicación pendiente de aprobación para la cuenta identificada
  (por nombre de cuenta, o la única cuenta con algo pendiente si no se nombra ninguna), una frase
  de aprobación que además mencione una red (p. ej. "publica en linkedin") MUST aprobar esa
  publicación pendiente, no intentar un reintento — sin importar si la red mencionada coincide o
  no con las redes habilitadas en esa cuenta.
- **FR-007**: El comando de reintento (cuando sí aplica, porque no hay publicación pendiente sino
  solo una publicación anterior) MUST seguir funcionando igual que hoy: sube de nuevo lo último
  publicado, limitado a las redes/formatos mencionados.
- **FR-008**: Toda respuesta del comando de reintento (éxito o el mensaje de "no encontré la
  última publicación") MUST enviarse al mismo chat de Telegram donde se escribió el comando, no a
  un chat fijo.
- **FR-009**: El sistema MUST seguir registrando el origen de la aprobación (persona vs. envío
  automático) igual que hoy, sin importar si la aprobación llegó por botón o por texto.

### Key Entities

- **Cuenta de contenido**: ya existente; su atributo "Publicar solo" (`autoPublish`) decide si se
  pregunta o se publica directo. No cambia con esta feature.
- **Aviso de publicación pendiente**: el mensaje de Telegram "¿Lo subo?"; pasa de ser solo texto a
  incluir botones, atado al lote/cuenta que generó la publicación.
- **Comando de reintento**: la instrucción "publica \<red\> [formato]" para volver a subir una
  publicación anterior; se redefine su condición de activación (solo cuando no hay nada pendiente
  de aprobar) pero no su comportamiento una vez activado.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Con "Publicar solo" apagado, aprobar una publicación toma un solo toque en Telegram,
  sin que la persona tenga que recordar ni escribir ningún texto.
- **SC-002**: Escribir una frase de aprobación que mencione el nombre de una red (como "publica en
  linkedin") cuando hay una publicación pendiente produce la publicación, en el 100% de los casos,
  en vez de un mensaje de "no encontré la última publicación".
- **SC-003**: Toda respuesta a un comando de publicación o reintento aparece en el mismo chat de
  Telegram donde se escribió el comando, nunca en otro chat distinto sin que la persona lo note.
- **SC-004**: El comportamiento con "Publicar solo" prendido (publicar directo, sin preguntar) no
  cambia respecto a hoy.

## Assumptions

- El botón de aprobar reemplaza la pregunta de texto solo para el caso binario "publicar tal
  cual" / "no publicar"; las variantes "cambiar algo antes" y "saltar esta vez" siguen siendo
  comandos de texto como hoy (no se agregan botones para esas dos), salvo que la clarificación
  de abajo indique lo contrario.
- El botón usa el mismo mecanismo de callback y persistencia de lotes (`Batch`, `si:<id>`/`no:<id>`
  o equivalente) que ya usa `Notifier.announce()` para postulaciones, para no duplicar
  infraestructura de botones.
- "Publicar solo" (`autoPublish`) ya existe y su comportamiento actual (publicar sin preguntar)
  no se modifica; esta feature solo cambia cómo se pregunta cuando está apagado.
- El comando de texto "publica" y "publica \<cuenta\>" se mantienen sin cambios en su redacción
  para quien prefiera escribir en vez de tocar el botón.
- Esta feature no cambia qué se publica (texto, imágenes, video) ni las reglas de qué cuenta elige
  Hirebar cuando hay varias; solo cambia cómo se aprueba y cómo se distingue aprobar de reintentar.

## Clarifications

### Session 2026-12-12

- Q: Al tocar "No" en el botón de publicar, ¿debe ofrecer también ahí mismo las opciones de
  "cambiar algo" y "saltar", o alcanza con que "No" equivalga solo a "post salta" y quien quiera
  cambiar algo lo siga escribiendo por texto? → A: Alcanza con que "No" equivalga a "post salta";
  "cambiar algo antes de publicar" sigue siendo solo por texto.
- Q: Cuando hay una publicación pendiente de aprobar y la persona escribe "publica \<red\>",
  ¿debe siempre interpretarse como aprobar la pendiente, o solo si la red mencionada es una de las
  que esa cuenta tiene habilitadas? → A: Siempre se aprueba la pendiente de esa cuenta, sin mirar
  qué red se mencionó; no se exige que la red coincida con las habilitadas en la cuenta.
