# Feature Specification: Freelancer sin saber inglés (EN·CHAT)

**Feature Branch**: `feature/HB-039-044-primeros-clientes-freelancer-sin-ingles`

**Created**: 2026-12-06

**Status**: Done

**Input**: Port de la spec 044 del fork de Victor (`VictorMMosqueraG/Hirebar`): `FreelancerSource`
filtraba por `languages[]=es` en la API (perdiendo proyectos en español mal etiquetados) y
descartaba sin usar la lista de respaldo (`backup`) que ya armaba `screen(...)`. Además, Victor
quería aceptar proyectos en inglés que se trabajan solo por escrito, traduciendo con la IA.

## Alcance portado

- `FreelancerSource` ya no envía `languages[]=es`: el idioma se decide por el texto
  (`FreelanceClassifier.looksEnglish`), no por la etiqueta de la API.
- `FreelanceRadar` ahora usa `SourceResult.backup` para completar la lista cuando faltan hits
  principales (antes se descartaba por completo).
- `FreelanceClassifier.classified(...)`: con `AgentSettings.englishChat` prendido (por defecto
  `true`), un proyecto en inglés que no pide llamada/reunión/voz pasa como `EN·CHAT`; si pide hablar,
  se descarta con el motivo "en inglés y pide hablar". Las palabras de voz viven en
  `perfil-busqueda.json` (`freelance.englishChat.voiceWords`).
- `instrucciones-freelance.md`, sección 3b: cómo redactar una propuesta `EN·CHAT` (inglés sencillo,
  sin prometer llamadas, traducción guardada en `historial-propuestas.md`).
- Paginación de Freelancer configurable (`freelance.freelancerPages`/`freelancerPageSize` en
  `perfil-busqueda.json`) en vez de 3 offsets fijos en el código.

## No portado (fuera de alcance de este paquete)

- El flujo de traducción en `instrucciones-seguimiento.md` (responder a un cliente `EN·CHAT` que
  escribió de vuelta, con campos `textInSpanish`/`clientMessageInSpanish` en la propuesta) no se
  portó: requiere tocar el modelo `Proposal`, `ExecutionApprovals` y la UI de aprobación en
  Telegram, un cambio de otro orden de tamaño. Mientras tanto, una respuesta de seguimiento a un
  cliente `EN·CHAT` se redacta como cualquier otra (en español); la persona la traduce a mano si
  hace falta.

## Success Criteria

- `FreelancerSourceQueryTests`: la URL de página nunca incluye `languages`, y la paginación respeta
  `freelancerPages`/`freelancerPageSize` del perfil.
- `FreelanceEnglishChatTests`: un proyecto en inglés sin palabras de voz pasa como `EN·CHAT`
  (`allowingEnglishChat: true`); uno que pide llamada se descarta con `.englishSpeaking`; con el
  interruptor apagado, se descarta como antes.
- `RadarTests`: con una fuente que declara `announcesBackup` y manda hits de respaldo, el lote
  final los incluye cuando faltan principales; sin esa declaración, el respaldo se ignora.
