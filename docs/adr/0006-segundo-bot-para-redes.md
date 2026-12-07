# ADR-0006: Segundo bot de Telegram para redes

## Estado

Aceptado · 2026-11-30

## Contexto

Un solo bot recibe las listas de empleo, freelance y correos, las alertas urgentes y todo lo del
agente Contenido (imágenes, videos, guiones y notas de voz). En un mes el chat mezcla decenas de
mensajes por día y la persona pidió separar lo de redes de lo de trabajo sin sacar el agente
Contenido del repositorio.

## Decisión

El agente Contenido usa un segundo bot de Telegram, opcional, con su propio token, su propia
posición de lectura y su propio chat. Es otra instancia del adaptador `ChatChannel`; no hay un
adaptador nuevo.

- El bot de redes se conecta solo al ID de usuario ya anclado en el bot de trabajo (ADR-0005), en su
  chat privado; como el ID ya fue confirmado, no se vuelve a pedir confirmación del nombre.
- Cada mensaje sale por el canal del agente que lo produce; cada comando se acepta solo en el bot
  que le corresponde según `Resources/comandos.json`.
- Sin bot de redes, todo sale por el bot de trabajo, como antes.

## Consecuencias

- Dos chats separados en el teléfono; las notas de voz y "publica" llegan sin ambigüedad a Contenido.
- `config.json` y `estado/corrida.json` suben a la versión 3.
- `Notifier` y `Controller` reciben el canal según el agente; los tests usan dos dobles de
  `ChatChannel`.

## Alternativas consideradas

| Alternativa | Por qué no |
|---|---|
| Un grupo con temas (topics) en un solo bot | ADR-0005 atiende solo chats privados; abrir grupos cambia el modelo de identidad |
| Otra app o repositorio para redes | La persona pidió mantenerlo en Hirebar |
| Silenciar o filtrar mensajes dentro del mismo chat | No separa las notas de voz ni las aprobaciones |

## Referencias

- Spec `041-bot-redes`, ADR-0005, `ARCHITECTURE.md` §4.2, §4.3 y §6.
