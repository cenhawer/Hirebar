# Spec 070: Paridad de la UI del bot de redes con el bot de trabajo

## Problema

En Ajustes → Telegram y avisos, la sección "Bot de redes" (segundo bot de Telegram, dedicado a
Contenido) no refleja el mismo estado que la sección "Telegram" del bot de trabajo una vez
conectado: no muestra a nombre de quién quedó conectado (la cuenta de Telegram, fuente de verdad,
es la misma que ancla al bot de trabajo) ni ofrece enviar un aviso de prueba, aunque el flujo de
vinculación es idéntico salvo por tratarse de un bot distinto.

## Solución

`SocialChannelState.connected` pasa a llevar el `ChannelOwner` (ya disponible en
`Config.channelOwner`, el mismo que ancla al bot de trabajo), igual que `ChannelState.connected`.
La vista del bot de redes, conectado, muestra "Conectado como" con el mismo formato que el bot de
trabajo (`ChannelSettingsView.describe`) y un botón "Enviar aviso de prueba" que usa el
`Notifier` de destino `.social` ya existente (`Controller.sendSocialTestMessage()`).

## Criterios de aceptación

- SC-001: con el bot de redes conectado, el estado expone el mismo `ChannelOwner` que tiene
  anclado el bot de trabajo.
- SC-002: `Controller.sendSocialTestMessage()` envía por el canal `.social`, no por el de trabajo.

## Fuera de alcance

El paso de confirmación explícita ("¿Eres tú?") que sí tiene el bot de trabajo: el bot de redes
solo acepta al mismo `userId` ya confirmado por el bot de trabajo, así que repetir la
confirmación sería redundante.
