# Spec 076: Correcciones encontradas al revisar los logs (adjunto de CV, reintento de Chrome, aviso repetido)

## Problema

Revisión de los logs unificados de macOS de las dos instalaciones de Hirebar (encontró además una
instalación huérfana en el worker, cerrada fuera de este cambio) encontró tres fallas reales:

1. **El borrador de correo de una postulación por email nunca podía adjuntar la hoja de vida.**
   `instrucciones-empleo.md` le pide a la IA adjuntar la hoja de vida que mejor encaje a un borrador
   de Gmail (acción `draftEmail`), pero el adjunto de Gmail exige un `content` con el hash SHA-256
   real del archivo (`sha256:<hash>:<ruta>`) y la sesión de la IA no tiene ninguna herramienta para
   calcularlo: cada intento terminaba en "no pude crear el borrador: falta hash SHA-256".
2. **El reintento de conexión con Chrome hacía un intento más de los configurados.**
   `ControllerRuns.handleBrowserUnavailable` comparaba `attempts <= maxAttempts` para decidir si
   reintentar: con `reintentosNavegador = 3` (`Resources/motor.json`), el lote llegaba a intentar 4
   veces antes de rendirse, no 3, y el log mostraba mensajes como "intento 4 de 3".
3. **El aviso de permiso de notificaciones de macOS se repetía en cada intento, sin aportar nada
   nuevo.** `MacNotifications.show` reintentaba mostrar el permiso y escribía "Aviso no mostrado:
   macOS no tiene permiso de notificaciones para Hirebar" cada vez que fallaba, incluso cuando la
   persona ya había denegado el permiso: 57 líneas idénticas en 5 días en un solo log, sin que
   nada cambiara entre una y la siguiente.

## Solución

1. `ProfileRepository.resumeAttachments()` (puerto nuevo en `HirebarApplication`, implementado en
   `HirebarStorage/ResumeFiles.swift`) calcula el SHA-256 real de cada hoja de vida ya generada en
   PDF (`workspace/<variante>.pdf`) y construye la referencia `sha256:<hash>:<ruta>` lista para el
   adjunto de Gmail. `AgentPrompts.resumeAttachmentsSection()` agrega esa lista al prompt de
   ejecución de `.jobs`; `instrucciones-empleo.md` (§2b) le dice a la IA que copie ese
   `fileReference` tal cual y nunca intente calcular el hash ella misma.
2. `ControllerRuns.handleBrowserUnavailable` cambia la condición de reintento a
   `attempts < maxAttempts`, así que con `reintentosNavegador = 3` el lote se rinde después del
   tercer intento, no del cuarto.
3. `MacNotifications.show` solo escribe el aviso de permiso denegado una vez por hora
   (`DeniedWarningThrottle`, un actor sin estado global: vive como propiedad de la única instancia
   de `MacDesktopNotifications` que crea la raíz de composición, sin `static let shared`).

## Fuera de alcance

- No se agregó forma de detectar antes de la hora completa que un lote de prospección se quedó
  esperando un login o un captcha; el proceso de la IA solo entrega su salida completa al terminar,
  así que acortar ese timeout exige leer la salida mientras el proceso todavía corre, un cambio de
  arquitectura más grande que no entra en esta corrección puntual.
- No se tocó la revalidación de la sesión del CLI de IA del worker (operativo, no código) ni la
  instalación huérfana que corría ahí (cerrada aparte, sin relación con el código del repo).
