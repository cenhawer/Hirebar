# Feature Specification: Una pestaña por sitio y plantillas de correo y de posts

**Feature Branch**: `feature/HB-055-pestanas-y-plantillas`

**Created**: 2026-12-06

**Status**: Draft

**Input**: Al usar Hirebar con Gmail ya conectado, la persona notó que la IA abre muchas pestañas de
Chrome a la vez al revisar portales y redes, gastando recursos sin necesidad. Además quiere poder
definir de antemano plantillas de correo y de post en redes, con nombre y una descripción de cuándo
usarlas, para que la IA elija la más adecuada en cada caso en vez de redactar siempre desde cero.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Una sola pestaña por sitio (Priority: P1)

**Independent Test**: al correr cualquier tarea que revise LinkedIn, Workana, Freelancer o un
portal de empleo, las instrucciones que recibe la IA dicen explícitamente que use una sola pestaña
por sitio y la reutilice entre ofertas o perfiles.

**Acceptance Scenarios**:

1. **Given** una revisión de portales de empleo o freelance, **When** la IA sigue sus
   instrucciones, **Then** el texto le pide abrir una sola pestaña por sitio y navegar dentro de
   ella entre ofertas, no una pestaña nueva por cada una.
2. **Given** una revisión de seguimientos con varias propuestas activas en distintas plataformas,
   **When** la IA las revisa, **Then** reutiliza una pestaña por plataforma en vez de abrir una por
   propuesta.
3. **Given** publicar en LinkedIn, **When** la IA publica el borrador aprobado, **Then** usa una
   sola pestaña para esa red.
4. **Given** una instalación con estos archivos de instrucciones ya editados a mano por la persona,
   **When** Hirebar actualiza, **Then** respeta su versión y no la sobreescribe.

### User Story 2 - Plantillas de correo (Priority: P1)

**Independent Test**: con dos plantillas de correo guardadas, cada una con su "cuándo usarla", al
correr una prospección de prueba la IA elige la que mejor encaja con el caso o redacta libre si
ninguna aplica, y lo anota.

**Acceptance Scenarios**:

1. **Given** Ajustes → Plantillas, **When** la persona agrega una plantilla de correo con nombre,
   "cuándo usarla" y un esqueleto, **Then** queda guardada y disponible para la próxima tarea de
   prospección o seguimiento.
2. **Given** al menos una plantilla de correo guardada, **When** corre la prospección, **Then** el
   mensaje para la IA incluye el catálogo (nombre, cuándo usarla, esqueleto) de esas plantillas con
   instrucción de usarla si encaja o redactar libre si no.
3. **Given** ninguna plantilla de correo guardada, **When** corre la prospección, **Then** el
   comportamiento es igual al de antes (receta en prosa, sin catálogo).
4. **Given** Ajustes → Plantillas, **When** la persona intenta guardar sin escribir un nombre (o
   solo con espacios), **Then** no se guarda, se le avisa que cada plantilla necesita un nombre, y
   la pantalla de Plantillas queda abierta para corregirlo.
4. **Given** una plantilla ya no es útil, **When** la persona la borra desde Ajustes, **Then** deja
   de aparecer en el catálogo que recibe la IA.

### User Story 3 - Plantillas de post (Priority: P1)

**Independent Test**: con dos plantillas de post guardadas (por ejemplo, una de logro y otra de
búsqueda activa), al preparar un borrador de LinkedIn la IA elige la que mejor encaja antes de
escribir `borrador.md`.

**Acceptance Scenarios**:

1. **Given** Ajustes → Plantillas, **When** la persona agrega una plantilla de tipo post, **Then**
   queda disponible para la próxima preparación de contenido.
2. **Given** al menos una plantilla de post guardada, **When** se prepara un borrador para una
   cuenta de contenido, **Then** el mensaje para la IA incluye el catálogo de plantillas de post
   junto a la ficha de la cuenta, antes de pedir `borrador.md`.
3. **Given** ninguna plantilla de post guardada, **When** se prepara un borrador, **Then** el
   comportamiento es igual al de antes.

## Requirements *(mandatory)*

- **FR-001**: Los archivos de instrucciones que abren sitios web (portales de empleo, portales
  freelance, freelance, empleo, seguimientos, publicar en LinkedIn) incluyen la regla de usar una
  sola pestaña por sitio y reutilizarla.
- **FR-002**: Existe un modelo `ContentTemplate` (tipo correo o post, nombre, "cuándo usarla",
  esqueleto) persistido en el workspace, igual de duradero que `ContentAccount`.
- **FR-003**: Ajustes tiene una sección "Plantillas" para agregar, editar y borrar plantillas de
  correo y de post.
- **FR-004**: Los modos de redacción de correo (`prospecting`, `followUp`) incluyen en el prompt el
  catálogo de plantillas de tipo correo, con instrucción de usarlo si encaja o redactar libre si no.
- **FR-005**: El modo de preparación de post (`linkedInDraft`) incluye en el prompt el catálogo de
  plantillas de tipo post, con la misma instrucción.
- **FR-006**: Sin plantillas guardadas de un tipo, el prompt correspondiente no cambia respecto al
  comportamiento actual.
- **FR-007**: La persona no tiene que indicar qué plantilla usar: la IA decide sola según el "cuándo
  usarla" de cada una.

## Success Criteria *(mandatory)*

- **SC-001**: Ningún archivo de instrucciones que abre sitios web queda sin la regla de una pestaña
  por sitio.
- **SC-002**: Crear, editar y borrar una plantilla desde Ajustes no requiere tocar ningún archivo a
  mano.
- **SC-003**: Con plantillas guardadas, el catálogo llega completo (nombre, cuándo usarla, esqueleto)
  al prompt del modo correspondiente; sin ellas, el prompt es idéntico al de antes de este cambio.
