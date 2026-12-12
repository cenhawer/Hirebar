# Quickstart: validar botones de aprobación al publicar contenido

## Prerrequisitos

- `swift build --scratch-path "$HIREBAR_BUILD_PATH"` en verde.
- Una cuenta de contenido en Ajustes → Contenido con "Publicar solo" **apagado**, y otra (o la
  misma, en otra corrida) con "Publicar solo" **prendido**.
- Telegram conectado (chat de trabajo y, si aplica, chat de redes) o, para validar sin red, los
  dobles de prueba de `ChatChannel`/`Notifier` en `Tests/Fixtures/`.

## Escenario 1 — botón de aprobar (User Story 1, FR-001/FR-002)

1. Con "Publicar solo" apagado, correr "post" (o esperar el borrador programado) hasta que llegue
   el aviso "¿Lo subo?".
2. Verificar que el mensaje trae dos botones (aprobar / no publicar) y no pide escribir texto.
3. Tocar el botón de aprobar.
4. Esperado: se crea un lote `linkedin-publicar` para esa cuenta y llegan los enlaces publicados,
   igual que si se hubiera escrito "publica".

## Escenario 2 — botón de no publicar (FR-003)

1. Repetir el paso 1-2 del escenario 1.
2. Tocar el botón "No".
3. Esperado: mismo resultado que escribir "post \<cuenta\> salta" (no publica, lo confirma).

## Escenario 3 — "Publicar solo" prendido (User Story 2, FR-004)

1. Con "Publicar solo" prendido, dejar que termine de prepararse una publicación.
2. Esperado: no llega ningún botón ni pregunta; el siguiente aviso ya es la confirmación de
   publicado.

## Escenario 4 — texto "publica" sigue funcionando (User Story 3, FR-005)

1. Repetir el paso 1-2 del escenario 1.
2. En vez de tocar el botón, escribir "publica" en el mismo chat.
3. Esperado: mismo resultado que el escenario 1, paso 4.

## Escenario 5 — "publica en \<red\>" ya no se confunde con reintento (User Story 4, FR-006)

1. Con una publicación pendiente de aprobar y sin publicaciones previas en esa cuenta, escribir
   "publica en linkedin".
2. Esperado: publica la cuenta pendiente (igual que el escenario 1, paso 4); no aparece el mensaje
   "no encontré la última publicación".
3. Por separado: sin ninguna publicación pendiente, con una publicación previa ya subida, escribir
   "publica \<red\>".
4. Esperado: comportamiento de reintento sin cambios (sube de nuevo esa red).

## Escenario 6 — el reintento responde en el chat de origen (User Story 5, FR-008)

1. Sin publicación pendiente ni previa para una cuenta, escribir "publica \<red\>" desde el chat
   de trabajo.
2. Esperado: el mensaje "no encontré la última publicación" llega al chat de trabajo.
3. Repetir desde el chat de redes.
4. Esperado: el mensaje llega al chat de redes.

## Cobertura esperada en tests

Cada escenario de este quickstart corresponde a al menos un test en
`Tests/HirebarApplicationTests` contra dobles de `ChatChannel`/`Notifier`, sin red ni Telegram
real (principio VII). Ver `tasks.md` para el mapeo exacto FR-### → test.
