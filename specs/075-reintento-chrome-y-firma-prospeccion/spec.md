# Spec 075: Reintento de Chrome en curso y firma ausente en prospección

## Problema

Revisión de solo lectura sobre `develop` (después de liberar v0.5.2) que encontró dos fallas
residuales dejadas por la spec 073:

1. **Responder "sí" mientras el reintento automático de Chrome corre de verdad podía duplicar la
   ejecución.** `ControllerRuns.handleBrowserUnavailable` marca el lote como `.pending` mientras
   espera el temporizador del reintento, lo cual es correcto. Pero cuando ese temporizador por fin
   se cumplía e insertaba el lote de nuevo en la cola (`runNext()` → `launch()`), nada volvía a
   marcar el lote como `.running`: `launch()` nunca tocaba `batch.status`, solo lo hacía
   `approve()` al aprobar a mano. Mientras ese reintento automático estaba realmente en curso (ya
   corriendo en Chrome, no solo esperando), el lote seguía viéndose `.pending` en disco. Si la
   persona respondía "sí" en esa ventana, `Controller.approve` veía `batch.status == .pending`,
   volvía a aprobarlo y lo encolaba una segunda vez: al terminar el reintento automático, la
   segunda ejecución corría también, duplicando la postulación o el envío.
2. **El prompt de prospección contradice sus propias instrucciones sobre la firma y nunca le dice
   a la IA con qué marca presentarse.** `AgentPrompts.readingPrompt` le dice a la IA "No escribas
   firma ni datos de contacto al final del correo: Gmail la agrega sola al enviarlo", pero
   `Resources/inicial/instrucciones-prospeccion.md` seguía con una sección "Firma y web" que le
   pedía escribir la "Firma para los correos a clientes" (`clientSignature` de `perfil.json`) tal
   cual al final del cuerpo. Además, ese prompt nunca pasaba la Marca ni la Web configuradas en
   Ajustes (`ProfileDocument.clientSignature`, ya leíbles vía
   `ProfileRepository.clientSignature()`): aunque las instrucciones mencionaran esos datos, la IA
   nunca los recibía, así que no sabía si presentarse como la marca de la persona o como ella
   misma, lo que afecta en particular su marca VM Software.

## Solución

1. `ControllerRuns.launch` marca `batch.status = .running` (y persiste con
   `stores.batches.upsert`) al arrancar de verdad la ejecución, tanto si viene de una aprobación
   manual como de un reintento automático de Chrome. Así, mientras el reintento automático está
   realmente corriendo, el lote ya no se ve `.pending` y `Controller.approve` rechaza un "sí" que
   llegue en esa ventana con el mismo mensaje que para cualquier lote que ya está en curso.
2. `AgentPrompts.readingPrompt` (caso `.prospecting`) agrega una línea con la Marca y la Web reales
   vía la nueva `AgentPrompts.clientSignaturePresentation(owner:)`, que lee
   `stores.profile.clientSignature()`. `Resources/inicial/instrucciones-prospeccion.md` cambia su
   sección "Firma y web" por "Marca y web": ya no pide escribir un bloque de firma literal (coincide
   con "Gmail la agrega sola al enviarlo" del prompt), solo pide presentarse como la marca si el
   mensaje la trae, y mencionar la web una sola vez dentro del cuerpo si el mensaje la trae.

## Fuera de alcance

- No se tocó el envío real de prospección (`ControllerEmailSend`), que ya usa siempre la firma
  real de la cuenta de Gmail desde la spec 073.
- No se agregó edición de Marca/Web en Ajustes: el editor de perfil (`ProfileEditorView`) ya
  permite configurarlas; solo faltaba que el prompt de prospección las leyera.
