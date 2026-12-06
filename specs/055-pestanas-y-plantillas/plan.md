# Implementation Plan: Una pestaña por sitio y plantillas de correo y de posts

**Branch**: `feature/HB-055-pestanas-y-plantillas` | **Date**: 2026-12-06 | **Spec**: [spec.md](spec.md)

## Summary

- Parte 1 (sin código Swift): se agrega la regla "una sola pestaña por sitio, reutilízala, cierra
  al terminar" en `Resources/inicial/instrucciones-portales-empleo.md`,
  `instrucciones-portales-freelance.md`, `instrucciones-freelance.md`, `instrucciones-empleo.md`,
  `instrucciones-seguimiento.md` e `instrucciones-linkedin-publicar.md`. Se agregan los hashes del
  contenido anterior a `Paths.previousVersions` para que las instalaciones que no editaron esos
  archivos reciban la actualización.
- Nuevo modelo `ContentTemplate` en `HirebarDomain` (`TemplateKind` email/post, `name`, `whenToUse`,
  `skeleton`), calco de `ContentAccount`.
- Nuevo repositorio `ContentTemplateStore` en `HirebarStorage` (calco exacto de
  `ContentAccountStore`: `VersionedJSON.list`/`write`, archivo propio en el workspace).
- `Repositories.swift` (`HirebarApplication`) expone `contentTemplates: ContentTemplateStore`.
- `AgentPrompts.swift`: en `readingPrompt` para `.prospecting` y `.followUp`, se agrega el catálogo
  de plantillas `kind == .email` (si hay alguna) antes de la receta de redacción, con instrucción de
  usarla si encaja o redactar libre si no, y anotar cuál usó. En `contentPrompt` para
  `.linkedInDraft`, se agrega el catálogo `kind == .post` junto a `accountSheet(account)`, misma
  instrucción.
- UI: `TemplatesSettings` (`TemplatesEditor`/`TemplateSection`) en `Sources/Hirebar`, calco del patrón de
  lista editable que ya usa `ContentSettings.swift` para `ContentAccount`; nueva fila "Plantillas"
  en el sidebar de Ajustes (`Settings.swift`).

## Constitution Check

| Principio | Cumple | Cómo |
|---|---|---|
| I. Spec primero | ✅ | Este plan y `spec.md` preceden al código |
| IV. Datos de la persona locales y recuperables | ✅ | Plantillas en JSON versionado del workspace, igual que `ContentAccount`; nada sensible |
| VI. Sin literales de dominio | ✅ | Textos para la persona en String Catalog; sin plazos ni listas de palabras nuevas en código |
| VII. Probado sin red ni IA | ✅ | Tests del repositorio con fixtures en disco temporal; tests de `AgentPrompts` con dobles de `Repositories`, sin IA ni red |
| VIII. Hexagonal | ✅ | `ContentTemplate` vive en `HirebarDomain`; persistencia solo en `HirebarStorage`; `AgentPrompts` (`HirebarApplication`) solo lee el repositorio vía el puerto ya existente de `Repositories` |

## Archivos

- `Resources/inicial/instrucciones-{portales-empleo,portales-freelance,freelance,empleo,seguimiento,linkedin-publicar}.md`
- `Sources/HirebarStorage/Paths.swift` (hashes previos)
- `Sources/HirebarDomain/ContentTemplate.swift` (nuevo)
- `Sources/HirebarStorage/ContentTemplateStore.swift` (nuevo)
- `Sources/HirebarApplication/Repositories.swift`
- `Sources/HirebarApplication/AgentPrompts.swift`
- `Sources/Hirebar/TemplatesSettings.swift` (nuevo; `EditableTemplate`/`validatedTemplates()` en `SettingsModel.swift`)
- `Sources/Hirebar/Settings.swift`
- Tests: `Tests/HirebarStorageTests/ContentTemplateStoreTests.swift` (o el target que corresponda),
  `Tests/HirebarUseCaseTests/ContentTemplatePromptTests.swift`
