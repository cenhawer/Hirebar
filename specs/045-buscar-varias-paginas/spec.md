# Feature Specification: Buscar varias páginas en cada portal de empleo

**Feature Branch**: `feature/HB-045-buscar-varias-paginas`

**Created**: 2026-12-06

**Status**: Done

**Input**: Port de la spec 045 del fork de Victor (`VictorMMosqueraG/Hirebar`): LinkedIn, Computrabajo,
elempleo, Magneto y Get on Board solo leían la primera página de cada búsqueda, perdiendo la
mayoría de las vacantes (hasta 194 de 242 en el caso que documentó Victor para LinkedIn).

## Alcance portado

- Los 5 portales de empleo ahora leen varias páginas por búsqueda, configurables en
  `perfil-busqueda.json` (`jobs.portals.linkedInPages`, `computrabajoPages`, `elempleoPages`,
  `magnetoPages`, `getOnBoardPages`; LinkedIn además trae `linkedInJobWindowHours`/
  `linkedInContractWindowHours` en vez de las ventanas fijas `r10800`/`r86400`).
- Corte temprano: si una página no trae ninguna oferta nueva (todas ya vistas en corridas
  anteriores o repetidas dentro de la misma búsqueda), no se pide la siguiente página de esa
  búsqueda.
- Si una página falla (límite de LinkedIn, red, etc.), esa búsqueda se detiene sin reintentar;
  no bloquea las demás búsquedas ni portales.
- `TextTools.decodeEntities` ahora también decodifica entidades HTML hexadecimales
  (`&#xF3;` → `ó`), no solo decimales (`&#243;`); Computrabajo las necesitaba para títulos como
  "Automatización".

## No portado (fuera de alcance de esta sub-entrega)

- La lista ampliada de búsquedas de LinkedIn (User Story 3 de la spec 045: "desarrollador java",
  "spring boot", etc.) no se agregó: es un cambio de contenido de perfil, no de código, y queda
  para cuando se revise `perfil-busqueda.json` completo del usuario.
- Nada de las specs 046/047 (lectura de descripción para decidir, lista "Postula tú", resumen
  diario, API de Torre) se tocó: quedan como sub-entregas futuras del paquete 3.

## Success Criteria

- `LinkedInPagingTests`: con páginas que repiten resultados, se detiene temprano; nunca lee más
  páginas que `linkedInPages`; un fetch fallido detiene esa búsqueda sin reintentar.
- `TextToolsTests.testDecodeEntitiesHandlesHexadecimalEntities`: decodifica `&#xF3;`/`&#xf3;`.
- Los tests existentes de fixtures (`PortalFixtureTests`, `FreelanceDiscardCollectionTests`) siguen
  en verde con los mismos resultados.
