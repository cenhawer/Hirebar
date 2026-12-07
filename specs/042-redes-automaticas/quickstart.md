# Quickstart: Redes automáticas con voz clonada

## Una sola vez (la persona)

1. Crear la cuenta de ElevenLabs, pagar el plan Starter y copiar la clave de la API (Perfil → API Keys).
2. Hirebar → Ajustes → Contenido → Voz: pegar la clave y comprobarla.
3. Grabar la muestra de voz: de 1 a 3 minutos, en un lugar sin ruido ni eco, con el celular a un palmo,
   leyendo el texto de abajo con el mismo tono de los videos (cercano, con energía). También sirven las
   notas de voz que ya se le mandaron al bot leyendo guiones.
4. "Crear voz" y escuchar la prueba. Si suena bien, prender "Publicar solo" en la cuenta de la empresa.

## Texto para la muestra de voz

¿Sabes cuánto te cuesta de verdad hacer todo a mano en tu negocio? Mira, te lo explico rápido.
Imagínate que cada día pasas dos horas copiando pedidos de WhatsApp a un Excel. Dos horas por
veinticuatro días son cuarenta y ocho horas al mes. ¡Seis jornadas completas! Y ojo con esto: no es solo
el tiempo. Es el pedido que se pierde, el cliente que no vuelve y la factura que sale tarde.

¿Y sabes qué pasa? Casi siempre la solución no es una app gigante. Es conectar lo que ya tienes. Paso
uno: anota todo lo que haces a mano durante una semana. Paso dos: escoge lo que más tiempo te quita. Paso
tres: automatiza solo eso primero. Así de simple.

Antes de pagar por un sistema, hazte tres preguntas. ¿El código queda a mi nombre? ¿Me entregan avances
que yo pueda ver? ¿Y quién me responde si algo se cae a las tres de la mañana? Si no tienen respuesta…
ahí tienes tu respuesta.

En VM Software hacemos software a medida para negocios en Cali y toda Colombia. Comenta SISTEMA y te
cuento cómo empezar. ¡Nos vemos en el próximo video!

## Automático

```sh
swift build
swift test --filter "VoiceSynthesizerTests|AutoPublishTests|ContentAccountsMigrationTests"
scripts/coverage.sh
scripts/strings.sh
```
