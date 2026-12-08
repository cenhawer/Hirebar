# Spec 059: Aceptar "remoto" sin intensificador aunque cambie la ciudad

## Problema

`JobScreener.screen`/`score` solo trataban una vacante como 100% remota a efectos de ubicación
(`locationAcceptance`) cuando el texto contenía una frase de la lista `fullyRemote` (por ejemplo
"100% remoto", "full remote", "modalidad remota"). Una vacante que solo dice "remoto" o "remota",
sin ese intensificador, y cuya sede está en otra ciudad del mismo país (distinta de `homeCity`),
se rechazaba con "sede en \<ciudad> y no dice 100% remoto" — aunque sí dice que es remota.

La persona trabaja remoto desde casa: si una vacante dice remoto, la ciudad de la sede no debería
importar, sin importar si usa un intensificador o no. Solo debería rechazarse por ubicación
cuando la vacante es explícitamente híbrida o presencial (ya cubierto por la regla de `hybrid`,
que no cambia en este fix).

## Solución

`locationAcceptance` ahora recibe `saysRemote` (antes `saysFullyRemote`): la unión de
`fullyRemote` y `remoteHints` (que ya existía y cubre menciones simples como " remoto ",
" remota ", " remote "), en vez de solo `fullyRemote`. Se usa igual en `screen()` y en `score()`.
La regla de híbrido/presencial no cambia: sigue rechazando por texto explícito de modalidad
híbrida, independiente de esto.

## Criterios de aceptación

- SC-001: una vacante que dice "remoto" (sin intensificador) en una ciudad distinta a
  `homeCity` del mismo país se acepta (`.keep`), no se rechaza por ubicación.
- SC-002: una vacante sin ninguna mención de remoto, en una ciudad distinta a `homeCity`, sigue
  rechazándose por ubicación como antes.
- SC-003: una vacante explícitamente híbrida sigue rechazándose aunque mencione "remoto" en
  otra parte del texto (sin cambios, ya cubierto por la regla de `hybrid`).

## Fuera de alcance

Las reglas de visado/residencia por país (`otherPlaces`/`residencyPatterns`) y la lista
`fullyRemote` misma, que no se tocan.
