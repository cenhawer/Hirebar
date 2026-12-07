# Feature Specification: Torre por su API (no portada)

**Feature Branch**: ninguna — nota de spec, sin código

**Created**: 2026-12-06

**Status**: Fuera de alcance, pendiente de clarificación

**Input**: User Story 4 de la spec `046-mas-probabilidades` del fork de Victor: consultar la
búsqueda pública de Torre por código (sin navegador), con las mismas búsquedas de LinkedIn, solo
remoto, aplicando las mismas reglas de descarte.

## Por qué queda fuera

Víctor ya investigó esto el 3 de diciembre en su propio fork (`specs/046-mas-probabilidades/plan.md`
de `VictorMMosqueraG/Hirebar`) y lo marcó `[NEEDS CLARIFICATION]`: `search.torre.co/opportunities/_search`
responde `{"meta":{"message":"Invalid request"}}` a todas las formas de petición conocidas.

Se repitió la investigación de forma independiente el 6 de diciembre, con el mismo resultado:

- El endpoint sí valida su JSON en serio (los mensajes de error de decodificación revelaron parte
  real del esquema: `SkillQuery` espera `term` no `text`; `experience` es un enum cerrado con valores
  como `3-plus-years`; `RemoteQuery` no acepta un booleano plano). Pero en cuanto el body es
  sintácticamente válido, responde el mismo `"Invalid request"` genérico sin más detalle, probado con
  Origin/Referer/User-Agent de navegador real. Hay una validación adicional (probablemente una clave
  de API o un origen permitido) no deducible por prueba y error.
- La vía alterna — el endpoint que usa la app de Torre ya logueada (`torre.ai/api/search/opportunities/_search`) —
  sí respondió 200 con una sesión real, pero: (a) requiere la sesión autenticada de la cuenta de
  Torre de la persona, no es público; (b) busca por las preferencias/skills guardadas en el perfil de
  Torre de esa cuenta, no por texto libre como LinkedIn; (c) no fue posible capturar su body exacto
  (la app está compilada con Flutter/dart2js y cachea la referencia a `XMLHttpRequest` antes de que
  cualquier parche en la página pueda interceptarla).
- Torre mismo, en `torre.ai/apiforprofessionals`, dice que su API para profesionales está "en beta
  privada, solicitar acceso".

Según la misma disciplina que ya se usó en todas las sub-entregas de 046 (documentar el recorte de
alcance en vez de construir sobre algo no verificado): no se inventa un contrato de API. US4 queda
fuera de 046 hasta que haya una dirección y un cuerpo de petición verificados — con acceso oficial de
Torre, o con una captura real de DevTools de una búsqueda autenticada que muestre el body exacto.

## Estado de las demás historias de 046

US5 (PR #107), US1 (PR #108), US2 (PR #109) y US3 (PR #110) están cerradas y no dependen de esta.
046 se da por cerrada con 4 de 5 historias.
