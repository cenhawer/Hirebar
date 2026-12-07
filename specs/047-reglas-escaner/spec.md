# Feature Specification: Decidir cada regla del embudo en un solo lugar, con la descripción

**Feature Branch**: `feature/HB-047-reglas-escaner`

**Created**: 2026-12-06

**Status**: Done

**Input**: Primera sub-entrega de la spec `047-embudo-alineado` del fork de Victor: datos de noviembre/diciembre
mostraban 130 vacantes aprobadas y solo 12 con postulación (9%), y 2241 ofertas de LinkedIn descartadas por el
escáner viejo repartidas en motivos poco consistentes (modalidad en el título, años mencionados fuera de
contexto, inglés mencionado sin ser requisito). Las reglas de descarte vivían repetidas y a veces inconsistentes
entre los 5 portales de empleo.

## Alcance portado

- `Sources/HirebarDomain/JobRules.swift` (nuevo): motor único de reglas del escáner (`JobRule` E1–E10, A1–A4),
  con `JobRules.title(_:profile:)` (solo E5, hard blocks reales) para decidir sin abrir la vacante, y
  `JobRules.evaluate(_:profile:)` como punto único de decisión con título + descripción completa, aplicando en
  orden: título (E5) → listado (E8 salario, E9 antigüedad/aplicantes) → E1 idioma → E2 inglés pedido → E6 ajuste
  de stack → E7 años requeridos → E10 tarjeta profesional → E3 presencialidad → E4 lugar.
- `OfferFacts`: lo que cada portal sabe de una vacante sin abrirla (empresa, ubicación, remoto según el portal,
  salario, antigüedad, aplicantes, `legacyBlock` con lo que las reglas VIEJAS habrían dicho — para comparar en
  modo sombra en una sub-entrega posterior).
- `Sources/HirebarDomain/JobRuleSettings.swift` (nuevo) + campo `rules: JobRuleSettings` en `JobProfile`: listas
  configurables (menciones de inglés, exenciones, presencialidad, infraestructura, etc.) que antes vivían
  repartidas o hardcodeadas en cada portal.
- Los 5 portales (`LinkedInSource`, `ComputrabajoSource`, `ElempleoSource`, `MagnetoSource`, `GetOnBoardSource`)
  ahora solo descartan una vacante sin abrirla cuando el TÍTULO tiene un hard block real (`TitleBlockLog`,
  reutilizado entre los 5); cualquier otra cosa (modalidad, salario, años, inglés, presencialidad) se decide con
  la descripción completa vía `JobRules.evaluate`, no con el título o un campo suelto del listado.
- `profile.blocked` (la lista de hard blocks del título) ya no incluye "arquitecto"/"arquitecta"/"architect"/
  "staff"/"principal": esos roles ahora pasan como "reto" y se deciden con la descripción, en vez de bloquearse
  siempre por el título.
- `maxYearsRequired` sube de 5 a 6 años (`perfil-busqueda.json`, `Resources/inicial/search-profile.json`).
- `JobRadar.refine` (el único punto real donde se decide con la descripción) queda conectado al motor nuevo:
  antes de abrir cualquier vacante aplica `JobRules.listing` (E8/E9, corta sin descargar la página); si el
  portal ya trajo el cuerpo en el listado (Get on Board) o si hay que leer la página, evalúa con
  `JobRules.evaluate`, no con el `JobScreener.screen` viejo. `JobRules.title` (y por tanto `TitleBlockLog.open`)
  ahora también recibe la empresa y aplica el bloqueo por `profile.blockedCompanies` (regresión encontrada en
  revisión: se había perdido al mover el filtro de título a los 5 portales).

## No portado (fuera de alcance de esta sub-entrega)

- Modo sombra (comparar reglas viejas vs. nuevas antes de activarlas del todo) — sub-entrega siguiente.
- Migrar `instrucciones-empleo.md` para dejar solo las reglas de agente (A1–A4) y la migración de workspace
  (schemaVersion) — última sub-entrega de la spec 047.
- Métrica por regla en el resumen semanal (US6).
- API de Torre (spec 046, ya documentada como no portable en `specs/046-torre-no-portada.md`).

Detalle completo de las 6 user stories de la spec `047-embudo-alineado` en el plan de Victor; esta sub-entrega
cubre el motor de reglas (US2, US3, US4 y el recorte de US1 que no depende del modo sombra).

## Success Criteria

- `AlignedFunnelRulesTests`: 4 vacantes reales que sí recibieron respuesta pasan todas las reglas
  (`testSC001VacanciesThatGotAnAnswerPassEveryScannerRule`); 5 vacantes reales que debían salir fallan
  exactamente la regla documentada (`testSC002VacanciesThatMustLeaveFailTheirRule`).
- `testUS2TitleOnlyAppliesE5AndEnglishTitlesWithSpanishDescriptionsPass`: "Arquitecto de Software"/"Staff
  Engineer" ya no se bloquean por el título; "Practicante backend" sí.
- `testUS3RemoteAndPlaceAreReadFromTheTextAndThePortal` / `testUS4OnlyYearsOfExperienceCount`: remoto,
  presencialidad, lugar y años se leen de la descripción completa, no de un campo aislado.
- `PortalFixtureTests`: los 5 portales ahora incluyen en sus resultados títulos que antes se descartaban sin
  abrir por modalidad/salario/país (p. ej. Computrabajo/Elempleo ya no quedan vacíos), conservando
  `facts.legacyBlock` para la comparación de modo sombra.
- `JobRadarRefineTests` (nuevo, integración): una vacante vencida o con salario bajo se descarta sin llegar a
  pedir la descripción (E8/E9 en el listado); una híbrida se descarta al leer la descripción aunque el listado
  se vea bien; una vacante con cuerpo ya conocido (Get on Board) se evalúa sin una segunda descarga.
