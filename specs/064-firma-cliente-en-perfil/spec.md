# Spec 064: Firma de cliente editable en Ajustes → Perfil

## Problema

`perfil.json` tiene un campo `clientSignature` (nombre, cargo/marca, web, contacto) que
`AgentPrompts` usa para que la IA firme los correos que redacta directo (agentes
Contenido/Redes, que no pasan por `GmailSender`). No existe ninguna forma de escribir ese campo
desde la app: solo editando `perfil.json` a mano.

## Solución

`ProfileDocument` (y su `ProfileDocumentStore.load`/`save`) ganan el campo `clientSignature`
(tipo `ClientSignature`, ya existente). `ProfileEditorView` agrega una sección con los 4 campos,
con una nota aclarando que esto no afecta los correos que ya usan la firma real de Gmail
(postulaciones y prospección, spec 058/062) — solo a lo que la IA redacta directo.

## Criterios de aceptación

- SC-001: `ProfileDocumentStore.load` lee `clientSignature` de `perfil.json`.
- SC-002: `ProfileDocumentStore.save` escribe `clientSignature` sin tocar el resto del archivo.
- SC-003: Ajustes → Perfil muestra y permite editar los 4 campos.

## Fuera de alcance

Que el agente Contenido/Redes empiece a usar también la firma real de Gmail en vez de esta; sigue
siendo un campo manual a propósito (no todo correo redactado por la IA sale por Gmail).
