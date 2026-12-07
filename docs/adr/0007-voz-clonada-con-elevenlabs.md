# ADR-0007: Voz clonada con ElevenLabs para los videos

## Estado

Aceptado · 2026-11-30

## Contexto

Los videos de Contenido esperan una nota de voz de la persona por cada guion, y por eso casi no se
publican. Las voces sintéticas genéricas (Azure, ElevenLabs, edge) se descartaron el 4 nov 2026 por
sonar robóticas. La persona pide que su propia voz lea los guiones sin grabarlos.

## Decisión

Un puerto `VoiceSynthesizer` con un adaptador de ElevenLabs (clonación instantánea de voz y texto a voz
por su API HTTPS). La clave va en el Llavero; en la cuenta de contenido solo se guarda el ID de la voz.
El audio generado entra al mismo armado que la nota de voz.

## Consecuencias

- La persona no graba cada video; graba una muestra una sola vez.
- Costo mensual del plan de ElevenLabs y dependencia de un servicio externo; si falla, se vuelve a la nota
  de voz.
- La muestra de voz sale de la Mac hacia ElevenLabs; la retención de las muestras locales sigue
  `retencion.json`.

## Alternativas consideradas

| Alternativa | Por qué no |
|---|---|
| Voz Personal de Apple | Hecha para accesibilidad, suena más sintética y tiene fallas de idioma en macOS 26 |
| Modelos locales (XTTS, F5) | Pesados, licencias no comerciales y requieren instalar herramientas en ejecución (principio V) |
| Seguir con la nota de voz | Es el cuello de botella que motivó esta decisión |

## Referencias

- Spec `042-redes-automaticas`, ADR-0003, constitución (principios II, IV y V).
