# Spec 062: Pedir el scope gmail.settings.basic para traer la firma real

## Problema

La spec 058 agregó `GmailSender.fetchSignature(accessToken:)`, que llama a
`users.settings.sendAs.get` para traer la firma HTML real de la cuenta de Gmail y agregarla al
correo. Pero el token de OAuth que Hirebar pide (`GoogleOAuth.scope`) solo incluía
`gmail.send openid email`: sin permiso para leer la configuración de la cuenta, esa llamada
devuelve 403, `fetchSignature` la trata como "sin firma" (`catch`/`guard` silencioso) y el correo
sale sin la firma real de la persona, aunque sí la tiene configurada en Gmail.

## Solución

Se agrega `https://www.googleapis.com/auth/gmail.settings.basic` al scope de OAuth
(`GoogleOAuth.scope`) y a las instrucciones de conexión en Ajustes → Correo
(`EmailSettingsView.stepsText`), para que la persona lo agregue también en la pantalla de
consentimiento OAuth de Google Cloud Console al configurar su proyecto.

Al cambiar el scope, una cuenta ya conectada con el scope viejo necesita reconectarse (botón
Conectar Gmail de nuevo) para que Google emita un refresh token con el permiso nuevo; el scope
anterior no lo cubre.

## Criterios de aceptación

- SC-001: `GoogleOAuth.scope` incluye `gmail.settings.basic` además de `gmail.send`.
- SC-002: las instrucciones de Ajustes → Correo mencionan agregar `gmail.settings.basic` en la
  pantalla de consentimiento.

## Fuera de alcance

Detectar y avisar en la UI cuando el token guardado tiene el scope viejo (sin
`gmail.settings.basic`). Por ahora, si la firma sigue sin aparecer después de este cambio, hay
que reconectar Gmail a mano.
