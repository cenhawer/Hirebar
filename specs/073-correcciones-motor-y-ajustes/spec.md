# Spec 073: Correcciones de reintento de Chrome, firma de correos, instrucciones y horarios

## Problema

Revisión de cuatro fallas reales encontradas en el motor y en Ajustes:

1. **El reintento de Chrome borraba la aprobación y seguía reintentando después de un "no".**
   `Controller.scheduleBrowserRetry` liberaba la aprobación (`releaseApproval`) en cada intento
   fallido, no solo en el último, perdiendo la aprobación de un lote que todavía tenía reintentos
   pendientes. Además, al reintentar solo validaba que el lote siguiera existiendo, no que siguiera
   `.pending`: si la persona respondía "no" (el lote pasaba a `.discarded`) mientras el reintento
   esperaba, el siguiente intento igual se encolaba y actuaba sobre un lote ya descartado.
2. **Los correos de prospección podían llevar dos firmas.** El prompt de prospección le pedía a la
   IA redactar una firma con los datos de `ClientSignature` cuando estaba configurada, pero el envío
   real pasa por la API de Gmail, que ya añade la firma real de la cuenta: el correo salía con la
   firma escrita por la IA y, debajo, la firma real de Gmail.
3. **Ajustes vaciaba archivos de instrucciones que nunca existieron en disco.** Al guardar
   cualquier cambio en Ajustes, `saveInstructionFiles` reescribía los `N` archivos de instrucciones
   editables aunque nunca hubieran existido en el workspace, dejando un archivo vacío donde antes no
   había ninguno (y por tanto sin el contenido por defecto que se esperaba la próxima vez que se
   leyera).
4. **Los cambios de horario del motor no se aplicaban sin reiniciar Hirebar.** `Scheduler` guardaba
   su `policy` en una constante fijada en el `init`; guardar un nuevo horario en Ajustes actualizaba
   el archivo de configuración pero el `Scheduler` ya corriendo seguía usando la política con la que
   arrancó hasta el siguiente reinicio de la app.
5. **El placeholder de la firma de correos tenía datos personales reales.** Los campos de nombre y
   contacto de `ClientSignature` en el editor de perfil mostraban como ejemplo el nombre y el correo
   real de la persona que desarrolló Hirebar en vez de un placeholder genérico.

## Solución

1. `ControllerRuns.scheduleBrowserRetry` ahora solo libera la aprobación cuando se agotan los
   reintentos (`attempts > maxAttempts`) o cuando, al despertar, el lote ya no está `.pending`
   (se descartó mientras esperaba); en ambos casos deja de reintentar.
2. Se quita la sección de firma del prompt de `.prospecting` en `AgentPrompts` (la IA ya no escribe
   ni inventa una firma): el prompt indica explícitamente que Gmail la agrega sola al enviar. Se
   revierte la bandera `includeGmailSignature` de `EmailMessage`/`GmailSender`/
   `ControllerEmailSend`: el envío de prospección siempre pide la firma real de la cuenta de Gmail,
   sin condicionarla a si hay `ClientSignature` configurada.
3. `SettingsModel.loadInstructionFiles` distingue "no existe en disco" de "existe y está vacío" con
   el nuevo campo `InstructionFile.existedOnDisk`; `saveInstructionFiles` solo escribe un archivo
   que ya existía o que la persona llenó con texto, nunca crea un archivo vacío que no existía.
4. `Scheduler.policy` deja de ser constante y gana `updatePolicy(_:)`; `Engine.reloadSchedulerPolicy()`
   relee `EnginePolicy` desde disco y se lo pasa al `Scheduler` en caliente. `AppDelegate` lo llama
   desde `settings.onSaved`, así que un cambio de horario en Ajustes aplica de inmediato.
5. El placeholder de nombre y contacto en `ProfileEditorView` pasa a "Tu nombre" y
   "tu@correo.com · +57 ...".

## Fuera de alcance

- El resto de la sección "Firma para correos redactados por la IA" (los correos que sí redacta la
  IA directo, fuera de Gmail) sigue usando `ClientSignature` tal cual: solo cambia el caso de
  prospección, que va por Gmail.
- No se tocó el resto de `EnginePolicy` ni los demás horarios/cupos ya editables en Ajustes; solo
  se corrigió que el `Scheduler` en memoria se refresque al guardar.
