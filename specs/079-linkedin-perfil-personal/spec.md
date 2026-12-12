# Feature Specification: La publicación en LinkedIn asume perfil personal, no empresa

**Feature Branch**: `079-linkedin-perfil-personal`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "Al publicar en LinkedIn, Hirebar reportó 'URGENTE: sesión cerrada en
LinkedIn / No se publicó en LinkedIn: La página de empresa linkedin.com/company/cenhawer no está
disponible...' para una cuenta cuyo LinkedIn es un perfil personal (linkedin.com/in/cenhawer), no
una página de empresa. La URL que Hirebar intenta abrir para publicar siempre asume
'/company/{usuario}' sin importar si la cuenta es personal; eso no es realmente 'paramétrico', ya
que la forma de la URL está fija aunque el usuario cambie."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Publicar en un perfil personal de LinkedIn con solo el usuario (Priority: P1)

Cenhawer configura su cuenta de contenido con su usuario de LinkedIn ("cenhawer", su perfil
personal) sin escribir la URL completa. Cuando Hirebar publica, debe abrir su perfil personal
(`linkedin.com/in/cenhawer`), no una página de empresa que no existe.

**Why this priority**: Es el bug activo que está bloqueando publicaciones reales hoy: Hirebar
reporta "sesión cerrada" cuando en realidad abrió la URL equivocada.

**Independent Test**: Con una cuenta de contenido cuyo handle de LinkedIn es solo el usuario (sin
"/"), al publicar, Hirebar usa la URL del perfil personal de ese usuario.

**Acceptance Scenarios**:

1. **Given** una cuenta de contenido con el handle de LinkedIn "cenhawer" (sin "/"), **When**
   Hirebar prepara la instrucción para publicar, **Then** la URL que usa es
   `https://www.linkedin.com/in/cenhawer`, no `https://www.linkedin.com/company/cenhawer`.
2. **Given** esa misma cuenta, **When** la página de LinkedIn en esa URL existe y la sesión está
   activa, **Then** Hirebar publica sin reportar "sesión cerrada" por una URL inexistente.

---

### User Story 2 - Seguir publicando en una página de empresa cuando corresponde (Priority: P2)

Alguien que administra una página de empresa de LinkedIn (no un perfil personal) debe poder seguir
usándola como hoy.

**Why this priority**: No romper el caso que ya funciona (hay al menos una cuenta de prueba
configurada como página de empresa con la URL completa).

**Independent Test**: Con una cuenta cuyo handle de LinkedIn ya es la URL completa de una página de
empresa, publicar sigue usando esa URL exacta, sin cambios.

**Acceptance Scenarios**:

1. **Given** una cuenta de contenido con el handle de LinkedIn guardado como la URL completa de una
   página de empresa (p. ej. `linkedin.com/company/vm-software-solution`), **When** Hirebar
   prepara la instrucción para publicar, **Then** usa esa URL exacta, sin cambios respecto a hoy.

### Edge Cases

- ¿Qué pasa con las otras redes (Instagram, YouTube, TikTok), que no tienen esta distinción
  personal/empresa? No cambian: solo la plantilla de LinkedIn se corrige.
- ¿Qué pasa si alguien realmente quiere que Hirebar publique en una página de empresa de LinkedIn
  usando solo el nombre de usuario de esa página (sin escribir la URL completa)? Sigue sin poder
  hacerlo escribiendo solo el usuario desnudo; debe seguir escribiendo la URL completa de la
  página de empresa como handle, igual que hoy (ver User Story 2). Esta spec no agrega una forma
  de distinguir "usuario de perfil personal" de "usuario de página de empresa" cuando se escribe
  solo el nombre de usuario — ver Assumptions.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Cuando el handle de LinkedIn guardado para una cuenta de contenido es solo un nombre
  de usuario (sin "/"), Hirebar MUST construir la URL del perfil personal
  (`https://www.linkedin.com/in/<usuario>`), no la de una página de empresa.
- **FR-002**: Cuando el handle de LinkedIn guardado ya es una URL completa (contiene "/"), Hirebar
  MUST seguir usándola tal cual, sin modificarla ni reinterpretarla, igual que hoy.
- **FR-003**: El cambio MUST aplicar únicamente a la red LinkedIn; el comportamiento de Instagram,
  YouTube y TikTok con un handle de solo usuario no cambia.
- **FR-004**: El mensaje de error que hoy se reporta como "sesión cerrada" cuando en realidad la
  URL de destino no existe (por ser una página de empresa inexistente) MUST dejar de producirse
  para una cuenta con handle de solo usuario, una vez que la URL generada sea la correcta.

### Key Entities

- **Catálogo de redes** (`redes.json` / `NetworkCatalog`): su entrada de LinkedIn cambia la
  plantilla de perfil de `/company/{usuario}` a `/in/{usuario}` para cuando el handle es un
  usuario desnudo. No se agregan entidades ni campos nuevos.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Una cuenta de contenido con el usuario de LinkedIn como handle (sin URL completa)
  publica en su perfil personal correcto, sin reportar "sesión cerrada" por una URL inexistente.
- **SC-002**: Una cuenta con la URL completa de una página de empresa como handle sigue publicando
  en esa página exacta, sin ningún cambio de comportamiento.

## Assumptions

- Hirebar es para una persona por instalación (ver `AGENTS.md`); el caso por defecto al escribir
  solo un usuario de LinkedIn es su perfil personal, no una página de empresa. Quien administre una
  página de empresa ya tiene el mecanismo existente (escribir la URL completa como handle) y esta
  spec no lo cambia.
- No se agrega un campo "tipo de cuenta" (personal/empresa) a `ContentAccount` ni a `NetworkAccount`:
  alcanza con cambiar qué URL se arma a partir de un usuario desnudo, y seguir soportando el
  mecanismo ya existente de URL completa para cualquier otro caso.
- Esta spec no cambia el modelo de datos guardado (`handle` sigue siendo un `String`); solo cambia
  la plantilla de `redes.json` y la lógica que ya existe en `NetworkCatalog.profileURL`.
