# Feature Specification: Redes automáticas con voz clonada

**Feature Branch**: `feature/HB-042-redes-automaticas`

**Created**: 2026-11-30

**Status**: Draft

**Input**: Revisión de métricas del 30 nov 2026: Hirebar prepara contenido que casi no se publica
(de 8 piezas salieron 2), los videos esperan la nota de voz de la persona y en TikTok la gente se va
en el primer segundo (3,7 a 5,2 s vistos de videos de 34 a 41 s; menos del 4 % los termina). TikTok
da de 10 a 30 veces más vistas que Instagram con el mismo video. La persona pide que Hirebar publique
solo, sin pedirle nada, en todas las redes de la empresa, y que los videos lleven su voz clonada para
no tener que grabar cada guion.

## Clarifications

### Session 2026-11-30

- Q: ¿Qué se publica solo? → A: Los posts (carruseles) en Instagram, en la página de LinkedIn de la
  empresa y en las publicaciones del canal de YouTube; los videos en TikTok, Instagram (Reel), YouTube
  (Short) y la página de LinkedIn. Sin aprobación previa.
- Q: ¿LinkedIn personal? → A: No. Nada se publica en el perfil personal; la cuenta "personal" se quita.
- Q: ¿Facebook o WhatsApp Business? → A: No.
- Q: ¿La voz? → A: La de la persona, clonada con ElevenLabs (clonación instantánea). Las voces
  sintéticas genéricas siguen descartadas.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Voz clonada para los videos (Priority: P1)

La persona sube una vez una muestra de su voz (de 1 a 3 minutos) en Ajustes → Contenido → Voz.
Desde ahí cada guion se convierte en audio con su voz y el video sale narrado sin que grabe nada.

**Acceptance Scenarios**:

1. **Given** la clave de ElevenLabs pegada en Ajustes, **When** la persona la comprueba, **Then** la
   app la valida y la guarda en el Llavero; una clave inválida no se guarda.
2. **Given** una clave válida y un audio de muestra (archivo o las últimas notas de voz enviadas al
   bot de redes), **When** la persona crea la voz, **Then** la app crea el clon, guarda solo su ID en
   la cuenta de contenido y muestra "Voz lista".
3. **Given** una cuenta con voz clonada, **When** termina la preparación de un video, **Then** Hirebar
   genera el audio del guion con esa voz y arma el video con el mismo proceso que usa la nota de voz
   (escenas cuadradas con cada frase y subtítulos).
4. **Given** que ElevenLabs falla o se acabaron los créditos, **When** se prepara un video, **Then** el
   video queda sin publicar y llega por el bot de redes la vista previa con el guion para grabarlo, como
   antes de esta spec, con el motivo.
5. **Given** una cuenta sin voz clonada, **When** se prepara un video, **Then** todo funciona como
   antes (vista previa y nota de voz).

---

### User Story 2 - Publicación automática (Priority: P1)

Con "Publicar solo" prendido en la cuenta, Hirebar publica el post y el video en todas las redes
configuradas al terminar de prepararlos, sin esperar "publica", y avisa por el bot de redes con los
enlaces.

**Acceptance Scenarios**:

1. **Given** "Publicar solo" prendido y un carrusel listo, **When** termina la preparación, **Then**
   Hirebar lo publica en Instagram, en la página de LinkedIn y en las publicaciones de YouTube, y el bot
   de redes recibe "Publicado en <red>: <enlace>" por cada una.
2. **Given** "Publicar solo" prendido y un video con voz listo, **When** termina el armado, **Then** se
   sube a TikTok, como Reel en Instagram, como Short en YouTube y en la página de LinkedIn, cada uno con
   su propio texto.
3. **Given** una red con la sesión cerrada en Chrome o un CAPTCHA, **When** toca publicar ahí, **Then**
   esa red no se publica, las demás sí, y el aviso empieza con "URGENTE: sesión cerrada en <red>".
4. **Given** que no se pudieron adjuntar todas las imágenes o el video, **When** se publica, **Then** no
   se publica solo el texto en esa red.
5. **Given** "Publicar solo" apagado (por defecto en una instalación nueva), **When** termina la
   preparación, **Then** todo llega al bot de redes para aprobar con "publica", como hoy.
6. **Given** modo práctica de Contenido, **When** toca publicar, **Then** no publica y registra lo que
   habría publicado.
7. **Given** una publicación hecha, **When** se escribe en Telegram "borra <red>" en las 2 horas
   siguientes, **Then** Hirebar responde con el enlace para borrarla a mano (Hirebar no borra).

---

### User Story 3 - Contenido que retiene y trae conversación (Priority: P1)

**Acceptance Scenarios**:

1. **Given** las nuevas reglas de `instrucciones-contenido.md`, **When** se prepara un video, **Then**
   el guion tiene entre 35 y 60 palabras (15 a 25 s), la escena 1 muestra la frase gancho escrita desde
   el primer cuadro y la voz empieza en el cuadro 0.
2. **Given** el cierre del video o del post, **When** se escribe la invitación, **Then** pide comentar
   una palabra clave ("Comenta COTIZACIÓN y te mando la lista"), no escribir al DM.
3. **Given** un video listo, **When** se escribe `video/texto.md`, **Then** trae una sección por red
   (TikTok, Instagram, YouTube con título de máximo 60 caracteres igual al gancho, LinkedIn) y cada
   publicación usa la suya.
4. **Given** la versión anterior de `instrucciones-contenido.md` o `instrucciones-contenido-publicar.md`
   sin editar, **When** arranca Hirebar, **Then** se reemplaza por la nueva; si la persona la editó, se
   respeta.

---

### User Story 4 - Cuentas de la empresa por red (Priority: P2)

**Acceptance Scenarios**:

1. **Given** Ajustes → Contenido, **When** la persona abre la cuenta de la empresa, **Then** puede
   marcar en qué redes publica (Instagram, LinkedIn página, YouTube, TikTok) y el usuario o enlace de
   cada una.
2. **Given** la cuenta "personal" de la versión anterior, **When** se migra `contenido/cuentas.json`,
   **Then** queda apagada (no se borra) y la cuenta de la empresa queda con las cuatro redes.
3. **Given** la revisión de rendimiento, **When** corre, **Then** lee las cuatro redes y escribe una sola
   tabla en `contenido/<cuenta>/rendimiento.md`.

### Edge Cases

- TikTok no permite carruseles de imágenes desde la web en todas las cuentas: si no hay opción de fotos,
  el post no se publica en TikTok y no cuenta como fallo.
- Las publicaciones de YouTube (pestaña Publicaciones) pueden no estar habilitadas en el canal: igual que
  arriba.
- Un clon de voz que suena mal no se arregla con reglas: la persona puede borrar la voz en Ajustes y
  volver a la nota de voz.
- La etiqueta de contenido generado con IA se activa al publicar en TikTok y YouTube cuando la plataforma
  la ofrece.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Nuevo puerto `VoiceSynthesizer` en `HirebarApplication` (crear voz desde muestras,
  sintetizar texto a un archivo de audio, comprobar clave) con un adaptador ElevenLabs en un target
  propio; la clave vive en el Llavero.
- **FR-002**: El audio sintetizado entra a `MediaRenderer.renderVideoWithVoice` como si fuera la nota
  de voz; no se duplica la lógica de cuadrar escenas ni subtítulos.
- **FR-003**: `ContentAccount` agrega `voiceId`, `autoPublish` (por defecto `false`) y `networks`
  (lista de redes con usuario o enlace). `contenido/cuentas.json` sube de versión con migración y
  respaldo.
- **FR-004**: Con `autoPublish`, el lote de publicación se aprueba solo al terminar la preparación, con
  el aprobador `autoSend` en el registro; las acciones siguen pasando por la lista cerrada de la app.
- **FR-005**: Nuevas acciones en la lista cerrada: publicar post y video en TikTok y en YouTube.
- **FR-006**: Las reglas nuevas de contenido y de publicación viven en `Resources/inicial/` y tienen
  eval (incluido un caso de inyección en una página leída durante la revisión de rendimiento).
- **FR-007**: Ningún texto, plazo ni red escrito en el código: catálogo de redes en
  `Resources/redes.json`, textos en el String Catalog.
- **FR-008**: Enmienda de la constitución (principio II): las publicaciones del agente Contenido pueden
  salir sin aprobación si la persona prende "Publicar solo" en esa cuenta, confirmándolo de forma
  explícita; cada publicación se registra y se avisa con su enlace.

## Success Criteria *(mandatory)*

- **SC-001**: Con voz clonada y "Publicar solo", una ejecución de Contenido termina con publicaciones en
  las redes marcadas sin ningún mensaje de la persona (test con dobles de `VoiceSynthesizer`, `AIRunner`
  y `ChatChannel`).
- **SC-002**: Con ElevenLabs fallando, el video vuelve al flujo de nota de voz y nada se publica a medias.
- **SC-003**: `cuentas.json` de la versión 2 migra a la 3 con respaldo; la cuenta personal queda apagada.
- **SC-004**: La clave de ElevenLabs nunca aparece en archivos, registros ni en el prompt de la IA.
- **SC-005**: Los evals de `instrucciones-contenido.md` pasan con las reglas nuevas (guion de 35 a 60
  palabras, invitación a comentar, texto por red).

## Assumptions

- La persona paga el plan Starter de ElevenLabs (clonación instantánea, uso comercial).
- Las sesiones de Instagram, TikTok, YouTube Studio y LinkedIn de la empresa están abiertas en Chrome.
