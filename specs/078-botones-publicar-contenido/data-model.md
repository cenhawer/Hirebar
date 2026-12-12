# Data Model: Botones de aprobación al publicar contenido

Esta feature no agrega entidades de dominio ni cambia el esquema de los archivos existentes. Usa
las que ya existen:

## ContentAccount (sin cambios)

- `autoPublish: Bool` ya decide si se pregunta o se publica directo (`HirebarDomain/ContentAccounts.swift:108`).
  No se agrega ningún campo nuevo.

## Batch (sin cambios)

- El lote `linkedin-borrador` (modo `linkedInDraft`) sigue terminando en `hecho` cuando la
  preparación acaba; esta feature no lo deja `pendiente` ni le agrega un estado de aprobación.
- El lote `linkedin-publicar` (modo `linkedInPublish`) se sigue creando igual que hoy, cuando se
  aprueba (por botón o por texto); no cambia su forma.

## Callback de botón (efímero, no persistido)

- Formato: `<verbo>:<accountId>`, igual que los demás botones de Hirebar (`autoon:<agentes>`,
  `si:<batchId>`).
- Verbos nuevos: `publicasi`, `publicano` (ver `research.md` §2). `accountId` es el mismo
  identificador que ya usa `ContentAccount.id`; no se crea ningún identificador nuevo.
- No se guarda en disco: se resuelve en el momento contra las cuentas y lotes ya existentes, igual
  que cualquier otro callback de botón hoy.
