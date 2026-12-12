# Quickstart: validar el fix de perfil personal de LinkedIn

## Prerrequisitos

- `swift build --scratch-path "$HIREBAR_BUILD_PATH"` en verde.

## Escenario 1 — handle desnudo resuelve a perfil personal (User Story 1, FR-001)

1. Correr `swift test --scratch-path "$HIREBAR_BUILD_PATH" --filter NetworkCatalogTests`.
2. Esperado: el nuevo caso que llama `profileURL(of: .init(rawValue: "linkedin"), handle:
   "cenhawer")` devuelve `"https://www.linkedin.com/in/cenhawer"`.

## Escenario 2 — handle con URL completa de empresa sigue sin cambios (User Story 2, FR-002)

1. Mismo comando de test.
2. Esperado: el caso existente con `handle: "linkedin.com/company/vm-software-solution"` sigue
   pasando sin modificarlo.

## Escenario 3 — validación end-to-end manual (opcional, con Hirebar real)

1. En Ajustes → Contenido, confirmar que la cuenta de LinkedIn tiene el handle como usuario
   desnudo (p. ej. `cenhawer`, sin URL completa).
2. Dejar que Hirebar prepare y publique una entrada de contenido en esa cuenta (o escribir
   "publica").
3. Esperado: ya no aparece "URGENTE: sesión cerrada en LinkedIn" por una página de empresa
   inexistente; la IA abre `linkedin.com/in/cenhawer`.
