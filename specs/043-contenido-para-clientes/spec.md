# Feature Specification: Contenido que trae clientes

**Feature Branch**: `feature/HB-043-contenido-para-clientes`

**Created**: 2026-12-02

**Status**: Draft

**Input**: Revisión del 1 y 2 de diciembre de 2026 en TikTok, Instagram y YouTube: las piezas tienen
entre 100 y 430 vistas en TikTok pero 0 comentarios, 0 mensajes y 0 clientes. El cierre "Comenta
PALABRA y te mando la plantilla" no trae comentarios y no hay cómo entregar lo prometido. En el primer
cuadro de los videos compiten el gancho escrito y el subtítulo de Hirebar, y la portada de TikTok
queda con una palabra cortada ("¿CUÁL DE"). Ninguna pieza dice qué hace la empresa ni cómo empezar.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Una sola invitación que lleva a una conversación (Priority: P1)

**Acceptance Scenarios**:

1. **Given** las reglas de `instrucciones-contenido.md`, **When** se prepara un carrusel o un video,
   **Then** el texto de cada red, la última lámina y la última escena invitan a escribir DIAGNÓSTICO
   para revisar el caso gratis, y no prometen plantillas ni archivos.
2. **Given** las últimas 3 líneas de `temas.md` sin una pieza de formato "oferta", **When** se escoge
   el tema, **Then** la pieza es de oferta: qué hace la cuenta, para qué negocio y cómo empezar, sin
   inventar clientes ni resultados.
3. **Given** que toca revisar rendimiento, **When** se escribe `rendimiento.md`, **Then** la tabla trae
   cuántos comentarios piden DIAGNÓSTICO en cada publicación.

### User Story 2 - La primera escena es la portada (Priority: P1)

**Acceptance Scenarios**:

1. **Given** una cuenta con subtítulos, **When** Hirebar arma el video, **Then** la escena 1 sale sin
   subtítulos y las demás con subtítulos.
2. **Given** la versión anterior de `instrucciones-contenido.md` sin editar, **When** arranca Hirebar,
   **Then** se reemplaza por la nueva; si la persona la editó, se respeta.

### User Story 3 - El video y el carrusel no compiten (Priority: P1)

Revisión del 2 dic: el carrusel y el video salían en TikTok al mismo minuto (09:12 y 09:13, 17:21 y
17:22) y se quitaban audiencia.

**Acceptance Scenarios**:

1. **Given** una cuenta con "Publicar solo", un borrador y un video listos, **When** Hirebar termina de
   prepararlos, **Then** publica solo los videos y deja el carrusel para `carruselDespuesHoras` después.
2. **Given** que esa hora cae entre `carruselSilencioDesde` y `carruselSilencioHasta`, **When** se
   calcula, **Then** el carrusel pasa a las `carruselHoraAlterna` del día que corresponda.
3. **Given** un carrusel pendiente cuya hora ya llegó, **When** corre el programador y Hirebar está
   libre, **Then** publica solo los carruseles de esa cuenta; lo pendiente sobrevive a un reinicio.
4. **Given** las reglas de publicar, **When** la lista aprobada trae solo videos, **Then** el borrador
   y las láminas se quedan donde están.

### User Story 4 - Enterarse cuando un cliente escribe en redes (Priority: P1)

**Acceptance Scenarios**:

1. **Given** las reglas de `instrucciones-seguimiento.md`, **When** corre el seguimiento, **Then** revisa
   mensajes directos y comentarios recientes de las cuentas de `contenido/cuentas.json` en Instagram,
   TikTok y YouTube, y propone una respuesta (`replyToClient`) para cada persona que escribió
   DIAGNÓSTICO o preguntó por un servicio; la respuesta final empieza con "CLIENTE INTERESADO".
2. **Given** una respuesta aprobada cuyo destino es un comentario, **When** se envía, **Then** se
   responde ese comentario y no uno nuevo.

## Success Criteria

- **SC-001**: `ReelRendererTests.testTheFirstSceneHasNoCaptionsBecauseItIsTheCover` pasa.
- **SC-002**: `InstructionTemplatesTests` y `RuleContractTests` siguen pasando.
- **SC-003**: `AutoPublishTests.testTheCarouselWaitsAndGoesOutAloneWhenItsTimeComes` y
  `testTheCarouselNeverLandsAtNight` pasan; el primer lote de "Publicar solo" trae 4 videos.
