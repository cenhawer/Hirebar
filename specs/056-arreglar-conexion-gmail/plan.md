# Plan 056

- `Sources/HirebarGmail/OAuthLoopbackListener.swift`: asignar `newConnectionHandler` antes de
  `listener.start(queue:)`, no después (dentro de `waitForCode`).
- `Sources/HirebarGmail/GoogleOAuth.swift`: `scope` pasa de `"...gmail.send"` a
  `"...gmail.send openid email"`.
- Sin cambios de persistencia, UI ni puertos: el bug estaba en el orden de arranque del listener y
  en el scope solicitado.

## Verificación

- `swift build` y `swift test --filter HirebarGmailTests` en verde.
- Manual: conexión real con una cuenta de Google de prueba (hecho en vivo con el usuario).
