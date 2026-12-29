# Spec 083: Reintento al enviar mensajes de Telegram

## Problema

`Telegram.send` (mensaje de texto, usado por avisos, botones y respuestas del motor) hace una sola
llamada HTTP y, si no llega respuesta (timeout o corte de red), solo lo registra en el log — a
diferencia de `sendDocument`, `sendPhotos` y `sendVideo`, que ya reintentan.

Revisando los logs del sistema del 27-28 dic 2026 (subsystem `com.vmsoftware.hirebar`, categoría
`telegram`) aparecen 24 fallos "no se pudo enviar (sin respuesta)" en 2 días, la mayoría a los
pocos segundos de que un lote de IA se detiene por el watchdog de 1 hora (ver spec 084): justo el
aviso más importante de avisar — que algo se quedó colgado — es el que más veces no llega.

## Solución

`Telegram.send` reintenta hasta 2 veces (igual que `sendPhotos`) con una espera corta entre
intentos si la llamada no devuelve `message_id`, antes de darse por vencido y loguear el fallo.

## Fuera de alcance

- `sendDocument` no reintenta hoy tampoco, pero no apareció en los logs revisados; queda igual.
- La causa de por qué la llamada no responde (red, rate limit de Telegram) no se investiga aquí.
