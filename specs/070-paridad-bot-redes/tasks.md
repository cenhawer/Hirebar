# Tasks: Spec 070

- [x] `SocialChannelState.connected` lleva `owner: ChannelOwner` además de `bot: String`.
- [x] `SocialChannelSetup.state` arma `.connected` con el `channelOwner` de la config.
- [x] `Controller.sendSocialTestMessage()` envía un aviso de prueba por el notifier `.social`.
- [x] `SocialChannelSettingsView` muestra "Conectado como" y el botón "Enviar aviso de prueba".
- [x] Test: con `socialChannel` conectado, `state` expone el mismo owner que `channelOwner`.
- [x] Test: `sendSocialTestMessage()` llama al chat social, no al de trabajo.
