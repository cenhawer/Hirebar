# Feature Specification: Bot de Telegram propio para redes

**Feature Branch**: `feature/HB-041-bot-redes`

**Created**: 2026-12-06

**Status**: Done

**Input**: Port de la spec `041-bot-redes` del fork de Victor (commit `1bb245e`): todos los agentes hablan
hoy por un solo bot de Telegram, y lo del agente Contenido (borradores, imágenes, videos, guiones, notas
de voz) se mezcla con las listas de empleo, freelance, correos y alertas urgentes. El agente Contenido se
conecta a un segundo bot y deja de compartir el chat de Telegram con los demás agentes.

## Alcance portado

- `ChatDestination` (`Sources/HirebarDomain/ChatDestination.swift`): `.work`/`.social`, con
  `ChatDestination.of(_ agent: AgentKind)` (Contenido → `.social`, el resto → `.work`) y
  `ChatDestination.of(_ mode: Mode)`.
- `SocialChannel` en `Config`/`ChannelOwner`: usuario del bot de redes y su chat; `Config.socialChatId`
  devuelve 0 si el bot de trabajo no está anclado (la conexión de redes depende de la de trabajo).
- `SocialChannelSetup` (nuevo, `Sources/HirebarApplication/SocialChannelSetup.swift`): el bot de redes
  solo admite al dueño ya anclado del bot de trabajo, en su chat privado, sin pedirle confirmar su
  identidad otra vez (a diferencia de `ChannelSetup`, que sí pide confirmar); se desconecta solo
  (`ownerChanged()`) si se vuelve a anclar el bot de trabajo con otra cuenta.
- `ChannelSetup.onOwnerDropped`: callback nuevo, invocado en los 4 lugares donde se limpia
  `config.channelOwner`, para que `SocialChannelSetup.ownerChanged()` reaccione.
- `Notifier` con `destination: ChatDestination` (por defecto `.work`): su `chatId` lee
  `config.socialChatId` cuando el destino es `.social`.
- `TelegramExecutionAlerts` cambia de un `notifier: Notifier` fijo a un
  `notifiers: (ChatDestination) -> Notifier`, para que la alerta de pausa de Contenido llegue al chat
  correcto.
- `Telegram` (HirebarTelegram) recibe `keychainAccount:` (`workKeychainAccount`/`socialKeychainAccount`),
  así cada bot guarda su token en su propia cuenta del Llavero.
- `FileRunStateRepository` guarda `socialChatOffset` aparte del `chatOffset` del bot de trabajo
  (`socialOffsets: ChatOffsetStore`), para que cada bot lleve su propia posición de lectura de Telegram.
- `Controller`: `socialChat`/`socialNotifier`/`socialChannel`, `notifier(for:)`/`chat(for:)`,
  `reply(to:_:)` (el `reply(_:)` de siempre delega a `.work`), `handle(_:from:)` con un
  `performSocial`/`perform` separados por destino. Los comandos de contenido (`post`, `publica`, `video`,
  `rearmar`, nota de voz) en el bot de trabajo redirigen al de redes en cuanto este está conectado
  (`Commands.contentOnlyKinds`); sin el bot de redes conectado, todo sigue exactamente igual que antes.
- `SocialCommands` (nuevo): en el chat de redes solo se aceptan los comandos de contenido y un
  subconjunto general (`estado`, `corre`, `agente on/off`, `practica`, `reanudar`, ayuda), todos acotados
  al agente Contenido; cualquier otro comando responde indicando el bot correcto (`goTo`).
- UI de Ajustes: `SocialChannelSettingsView`/`SocialChannelSettingsModel` (token, vincular, quitar bot),
  integrada dentro de la misma pantalla "Telegram y avisos" junto al bot de trabajo; deshabilitada con un
  aviso hasta que el bot de trabajo esté anclado. El panel (menú de la barra de menús) agrega un segundo
  ícono con el estado del bot de redes.

## Divergencias respecto al fork de Victor

- Mi `Controller`/`Commands.swift` no tenía la separación `performControl`/`performRoutine`/
  `performContent`/`performProfile` dividida por bot que tiene el fork en este punto; en vez de
  replicarla exactamente, el enrutamiento por destino se hizo en `handle(_:from:)` y en un chequeo al
  inicio de `perform(_:)` (`contentOnlyKinds`), manteniendo la estructura existente de este código.
- `handleRecording`/`admits` ganaron un parámetro `to`/`from: ChatDestination` con valor por defecto
  `.work` para no romper los tests existentes que llaman a estas funciones sin destino explícito.
- No se tocó `comandos.json` con una tabla de "bot por verbo" (FR-006/FR-009/SC-005 del fork de Victor):
  el enrutamiento quedó en código (`Commands.contentOnlyKinds`, `SocialCommands.performSocial`) porque
  este repositorio no tenía antes ningún campo de metadatos por verbo en `comandos.json` y agregarlo
  solo para este caso habría sido una capa de indirección sin otro uso.
- No se migró el esquema de `config.json`/`corrida.json` (FR-004/SC-004 del fork de Victor): los campos
  nuevos (`socialChannel`, `socialChatOffset`) son opcionales con `decodeIfPresent`, así que un archivo
  existente se lee igual sin necesitar una migración de versión ni respaldo.

## Success Criteria

- `swift build`/`swift test` en verde (155 tests, 1 omitido, 0 fallas).
- `scripts/lint.sh origin/develop` y `scripts/check-conventions.sh origin/develop` en verde.
- Con el bot de redes sin conectar, el comportamiento es idéntico al de antes de esta spec (mismo
  `reply(_:)`, mismo bot, mismos comandos).
- Con el bot de redes conectado, los comandos de contenido en el bot de trabajo responden indicando el
  bot de redes en vez de ejecutarse ahí.
