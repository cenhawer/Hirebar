# Plan 057

- `Sources/HirebarDomain/ClientSignature.swift`: nuevo struct `ClientSignature { name, brand, web, contact }`, `isEmpty`.
- `Sources/HirebarStorage/ProfileStore.swift`: `ProfileExperience.clientSignature(from:)`, mismo patrón que `pastEmployers`/`achievements` (lectura directa del JSON, no `Profile.load()`).
- `Sources/HirebarApplication/Repositories.swift`: agregar `func clientSignature() -> ClientSignature` a `ProfileRepository`.
- `Sources/HirebarStorage/FileRepositories.swift`: implementar el método delegando a `ProfileExperience.clientSignature(from:)`.
- `Sources/HirebarApplication/AgentPrompts.swift`: `clientSignatureSection(_:)` estático e inyectarlo en el prompt de `.prospecting`.
- `Resources/inicial/instrucciones-prospeccion.md`: reemplazar con la versión adaptada (sin menciones a VM Software).
- `Resources/inicial/perfil.json`: agregar bloque `clientSignature` vacío a la plantilla.
- `Sources/HirebarApplication/Paths.swift` (o donde viva `previousVersions`): agregar el hash de la versión anterior de `instrucciones-prospeccion.md`.
- Tests: `EngineProfileTests` (firma presente/ausente, sección del prompt), fixture de la versión anterior de las instrucciones en `InstructionTemplatesTests`.

## Verificación

- `swift build`, `swift test`, `scripts/coverage.sh`, `scripts/lint.sh`, `scripts/check-conventions.sh` en verde.
