# Spec 057: Correos sin rebotes, con agencias y firma personalizada

Portado de la spec 048 del repositorio de Victor (VictorMMosqueraG/Hirebar), adaptado a esta
arquitectura. No incluye nada específico de su marca (VM Software): la firma es configurable por
cada persona en `perfil.json` → `clientSignature`, vacía por defecto.

## Problema

Los correos de prospección de Victor rebotaban ~9% (direcciones adivinadas o inválidas), no
llegaban a agencias aunque su regla lo pedía, y no mostraban ninguna firma/marca personal.

## Solución

1. Reescribir `Resources/inicial/instrucciones-prospeccion.md` con: cupo de 15 correos nuevos al
   día, freno automático si el rebote de los últimos 5 días hábiles supera 5%, reglas estrictas de
   "correo visto en dos fuentes" antes de usarlo, registro de rebotes en `prospeccion/rebotes.md`,
   inclusión de agencias y negocios con señal de compra, y uso de la firma configurada.
2. Nuevo tipo `ClientSignature` en el dominio (`name`, `brand`, `web`, `contact`), leído desde
   `perfil.json` → `clientSignature` igual que `pastEmployers()`/`achievements()`.
3. El prompt de `.prospecting` incluye la sección de firma (o dice explícitamente que no hay,
   para que la IA no invente nada).
4. Plantilla de `perfil.json` incluida con Hirebar trae un bloque `clientSignature` vacío.

## Criterios de aceptación

- SC-001: con una firma configurada, el prompt de prospección la incluye tal cual, sin inventar
  campos vacíos.
- SC-002: sin firma configurada, el prompt dice explícitamente que no hay firma.
- SC-003: la versión sin editar de `instrucciones-prospeccion.md` se reemplaza por la nueva en
  instalaciones existentes; si la persona la editó, se respeta (mecanismo ya existente en
  `Paths.previousVersions`).

## Fuera de alcance

Nueva UI de Ajustes para editar la firma (se edita directamente en `perfil.json`, igual que otros
campos de perfil hoy). Cualquier otra feature de las specs 039-049 de Victor.
