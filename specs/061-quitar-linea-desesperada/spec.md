# Spec 061: Quitar la línea de cierre desesperada del correo de prospección

## Problema

Las reglas de redacción para clientes (`instrucciones-prospeccion.md`) pedían cerrar cada correo
con la línea "Si no te interesa, responde 'no' y no te vuelvo a escribir." La persona la
encuentra desesperada: suena a que necesita el trabajo, no a una oferta de valor.

## Solución

Se quita esa línea de la instrucción; el correo cierra con la pregunta de cierre normal (sí/no
sobre lo que se propone), sin la frase de "no te vuelvo a escribir". Se registra el hash anterior
del archivo en `Paths.previousVersions` para que las instalaciones existentes (incluida la de la
persona) reciban el cambio en el próximo arranque, respetando el mecanismo ya usado en la spec
057.

## Criterios de aceptación

- SC-001: `instrucciones-prospeccion.md` ya no contiene la frase "no te vuelvo a escribir".
- SC-002: una instalación existente con la versión anterior sin editar recibe el reemplazo al
  arrancar (hash agregado a `previousVersions`).

## Fuera de alcance

El resto de las reglas de prospección (cupo diario, agencias, negocios), que no cambian.
