# Spec 056: Arreglar conexión de Gmail

## Problema

"Conectar Gmail" en Ajustes siempre fallaba con "No pude hablar con Google. Revisa tu conexión e
inténtalo de nuevo.", incluso con Client ID y Client Secret correctos y una cuenta de prueba bien
configurada en Google Cloud Console.

## Causas (dos bugs independientes)

1. `OAuthLoopbackListener.init()` llamaba `listener.start(queue:)` antes de asignar
   `newConnectionHandler`. `Network.framework` rechaza esa secuencia de inmediato
   ("Started without setting either new connection handler or new connection group handler"),
   así que el flujo nunca llegaba a abrir el navegador de consentimiento.
2. El scope pedido a Google era solo `gmail.send`. Google autorizaba y devolvía `refresh_token`,
   pero sin `openid`/`email` nunca entregaba `id_token`, y `GoogleOAuth.authorize` necesita el
   email de la cuenta (extraído del `id_token`) para completar la conexión — así que descartaba
   un resultado que en realidad era exitoso.

## Criterios de aceptación

- SC-001: Con credenciales válidas, "Conectar Gmail" abre el navegador, completa el consentimiento
  y deja la cuenta conectada (sin error), identificando el email de la cuenta.
- SC-002: `OAuthLoopbackListener` arranca sin error de Network.framework en todos los casos.

## Fuera de alcance

Cualquier otro ajuste a Gmail/plantillas/pestañas (specs 054 y 055, ya mergeadas).
