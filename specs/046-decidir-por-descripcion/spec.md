# Feature Specification: Decidir empleo con la descripción, no solo con el título

**Feature Branch**: `feature/HB-046-decidir-por-descripcion`

**Created**: 2026-12-06

**Status**: Done

**Input**: User Story 5 de la spec `046-mas-probabilidades` del fork de Victor: LinkedIn (y los
demás portales con lectura de descripción) descartaban sin abrir la vacante títulos como
"Desarrollador", "Programador Senior" o "Ingeniero de Desarrollo" porque no mencionan ninguna
tecnología conocida en el título. Cada corrida pierde así unas 30 ofertas nuevas.

## Alcance portado

- `JobScreener.classify` seguía descartando por dos razones distintas sin diferenciarlas: un hard
  block real (`profile.blocked`, empresa bloqueada, solo frontend sin backend) y simplemente "el
  título no menciona ningún stack conocido". Se separó la primera razón en
  `JobScreener.obviousBlock(_:company:profile:)`, que `classify` ahora usa internamente (mismo
  comportamiento de siempre, sin cambios de resultado).
- LinkedIn, Computrabajo, elempleo y Magneto ahora solo descartan una oferta sin abrirla cuando
  `obviousBlock` encuentra un hard block (se registra "título obvio (\<palabra\>)"); cualquier otro
  título pasa como `Hit` con ajuste `.strong` provisional, para que `JobRadar.refine` decida con
  título + descripción completa, igual que ya hacía para los títulos que sí mencionaban tecnología.
- El tope de descripciones leídas por corrida (`motor.json` → `radares.empleo.revisadasPorBusqueda`)
  ya existía (lee las más recientes primero y deja las demás sin marcar como vistas); se subió de 15
  a 40 para absorber el volumen adicional de títulos ahora sin filtrar.
- Get on Board queda igual: ya decide con título + cuerpo de la oferta en su propia búsqueda, no usa
  este mecanismo.

## No portado (fuera de alcance de esta sub-entrega)

- El resto de la spec 046 (lista "Postula tú", seguimiento freelance cada 2h, resumen diario, API de
  Torre) se trabaja en sub-entregas separadas, en el orden que se acordó con el usuario.

## Success Criteria

- `JobScreenerTests.testObviousBlockDistinguishesHardBlocksFromSimplyUnmatchedTitles`: un hard block
  real (`php`, `practicante`) da el motivo; un título simplemente ambiguo (`Desarrollador Semi
  Senior`, `Programador`) no se bloquea.
- `RadarTests.testAmbiguousTitlesAreDecidedByDescriptionNotJustTitle`: dos títulos ambiguos iguales
  se deciden distinto según su descripción (NestJS pasa, Go+PHP+WordPress no pasa).
- `RadarTests.testOnlyUpToTheConfiguredCapOfDescriptionsAreReadPerRun`: con 60 ofertas nuevas, se
  examinan 40 (las más recientes), el resto queda para la siguiente corrida.
- `PortalFixtureTests`: LinkedIn y Magneto ahora incluyen entre sus resultados títulos que antes se
  descartaban sin abrir por no mencionar tecnología en el título (p. ej. "Senior Backend Developer
  (.NET)"), mientras que los que sí son hard block (p. ej. "aprendiz...", "...hibrido...") siguen
  fuera.
