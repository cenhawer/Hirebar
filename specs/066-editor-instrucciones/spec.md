# Spec 066: Editor de instrucciones de la IA en Ajustes

## Problema

Los 16 archivos `instrucciones-*.md` (prompts por tarea de cada agente) viven en el workspace
del usuario y solo se pueden editar yendo al Finder. Ya tienen un mecanismo de auto-actualización
(`Paths.previousVersions`, en `HirebarStorage/Paths.swift`) que repone el texto nuevo cuando el
usuario no los tocó, pero para editarlos a propósito no hay otra vía que el Finder.

## Solución

Ajustes → Instrucciones de la IA agrega una pantalla con lista de los 16 archivos a la izquierda
y un editor de texto a la derecha. Edición y guardado son simples (texto libre, sin validación de
formato): al guardar, cada archivo se escribe tal cual a su ruta en el workspace — exactamente lo
mismo que pasaría editándolo a mano, así que el mecanismo de `previousVersions` sigue funcionando
igual (si el usuario edita desde aquí, el hash deja de coincidir con una versión "conocida" y
futuras actualizaciones del instalador dejan de tocar ese archivo, igual que hoy).

## Criterios de aceptación

- SC-001: Ajustes → Instrucciones de la IA lista los 16 archivos y muestra el contenido del
  seleccionado.
- SC-002: Editar y Guardar escribe el archivo correspondiente en el workspace.
- SC-003: El resto de archivos no tocados no cambian al guardar.

## Fuera de alcance

Validación de formato o de placeholders dentro de los .md; sigue siendo texto libre, igual que
editándolo a mano.
