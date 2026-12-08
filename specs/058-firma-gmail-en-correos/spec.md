# Spec 058: Incluir la firma real de Gmail en los correos enviados

## Problema

`GmailSender.send` armaba el mensaje solo con el texto que redacta la IA (asunto + cuerpo en
texto plano) y lo mandaba por la API de Gmail (`messages.send`). La API no inserta
automáticamente la firma configurada por la persona en Ajustes de Gmail → Ver todos los
ajustes → General → Firma, así que todo correo enviado por `sendEmail` (prospección) salía sin
ella, aunque la persona sí tiene una firma real con su información de contacto configurada en su
cuenta.

Esto es independiente de `ClientSignature` (spec 057), que es un texto de cierre configurado en
`perfil.json` e inyectado en el prompt para que la IA lo escriba dentro del cuerpo del correo.
La firma de Gmail es la que la persona ya tiene configurada en su cuenta, aparte del texto del
correo.

## Solución

1. Antes de enviar, `GmailSender` consulta `users.settings.sendAs` con el access token ya
   obtenido y toma el campo `signature` (HTML) de la cuenta remitente por defecto.
2. El mensaje se manda como `multipart/alternative`: una parte `text/plain` con el cuerpo tal
   cual (sin firma, para no ensuciar el texto plano) y una parte `text/html` con el cuerpo
   escapado + `<br><br>` + la firma HTML.
3. Si no hay firma configurada (`nil`/vacía), se manda igual la parte HTML (solo con el cuerpo),
   para que el correo se vea igual en clientes que priorizan HTML.

## Alcance

Cubre `sendEmail` (prospección, vía `GmailSender`). El `draftEmail` que redacta el agente de
Redes directamente con el conector de Gmail durante la corrida `act` no pasa por este código
Swift (lo crea la IA con su propia llamada al MCP de Gmail) y queda fuera de este fix.

## Criterios de aceptación

- SC-001: con firma configurada en la cuenta, el correo enviado incluye esa firma en su parte
  HTML, sin alterar la parte de texto plano.
- SC-002: sin firma configurada, el correo se sigue enviando con una parte HTML válida (solo el
  cuerpo).
- SC-003: un fallo al consultar `sendAs` (red, 401, etc.) no bloquea el envío: se manda sin
  firma.

## Fuera de alcance

`draftEmail` vía el conector de Gmail usado por el agente de Redes. Cambios a `ClientSignature`
(spec 057).
