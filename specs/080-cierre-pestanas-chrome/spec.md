# Feature Specification: Hirebar cierra las pestañas de Chrome de un lote interrumpido

**Feature Branch**: `080-cierre-pestanas-chrome`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "Cuando un lote de la IA se interrumpe (se pasa de 1 hora, Hirebar se cierra o se cae a mitad de un lote), las pestañas y el grupo de Chrome que ese lote abrió se quedan huérfanos para siempre, porque todo el cierre depende de que el texto de instrucciones llegue vivo hasta el final. Hirebar mismo (no la IA) debe cerrar esas pestañas cuando detecta que mató o perdió un lote a medio camino."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - El lote que se pasó de 1 hora no deja pestañas abiertas (Priority: P1)

La persona tiene un lote corriendo (publicar contenido, revisar redes, buscar empleo, etc.) que se pasa del límite de 1 hora. Hirebar lo detiene como ya hace hoy, pero además cierra las pestañas de Chrome que ese lote abrió, sin tocar ninguna otra pestaña que la persona tenga abierta por su cuenta.

**Why this priority**: Es la causa más frecuente y silenciosa de la acumulación de pestañas: ocurre sin que la persona haga nada, y hoy no se repara sola.

**Independent Test**: Simular un lote que abre pestañas de Chrome y que supera el límite de tiempo; verificar que, al detenerlo, esas pestañas (y ninguna otra) terminan cerradas.

**Acceptance Scenarios**:

1. **Given** un lote con pestañas de Chrome abiertas por la IA, **When** supera 1 hora y Hirebar lo detiene, **Then** esas pestañas quedan cerradas y ninguna otra pestaña de Chrome se ve afectada.
2. **Given** un lote que no abrió Chrome (perfil de texto, correos, etc.), **When** supera 1 hora y se detiene, **Then** Hirebar no intenta cerrar nada de Chrome.

---

### User Story 2 - Reabrir Hirebar tras una caída no deja pestañas huérfanas (Priority: P2)

Hirebar se cerró o se cayó mientras un lote corría. Al volver a abrirse, además de marcar ese lote como pendiente otra vez (como ya hace hoy), cierra las pestañas de Chrome que ese lote interrumpido había dejado abiertas.

**Why this priority**: Pasa con menos frecuencia que el timeout, pero dentro de la misma causa raíz (el cierre depende de que el proceso termine vivo).

**Independent Test**: Simular un lote marcado `running` al arrancar Hirebar, con pestañas de Chrome todavía abiertas de ese lote; verificar que al recuperarlo también se cierran.

**Acceptance Scenarios**:

1. **Given** un lote que quedó `running` por una caída previa, con sus pestañas de Chrome aún abiertas, **When** Hirebar arranca y lo recupera, **Then** esas pestañas se cierran antes o junto con marcar el lote como pendiente.

---

### User Story 3 - Nunca se cierra una pestaña que la persona abrió por su cuenta (Priority: P1)

Mientras un lote corre o queda interrumpido, la persona sigue usando Chrome con normalidad (revisa su correo, entra a LinkedIn a ver notificaciones, etc.). El cierre de pestañas de un lote interrumpido no debe tocar esas pestañas de la persona.

**Why this priority**: Cerrar la pestaña equivocada (una del propio uso de la persona) sería peor que el problema original — pérdida de trabajo o de una sesión activa. Esta historia manda sobre el diseño de las otras dos: ante la duda, no se cierra nada.

**Independent Test**: Simular un lote de LinkedIn interrumpido mientras la persona ya tenía, desde antes de que el lote empezara, su propia pestaña de LinkedIn abierta; verificar que esa pestaña previa nunca se cierra.

**Acceptance Scenarios**:

1. **Given** una pestaña de LinkedIn que la persona ya tenía abierta antes de que el lote empezara, **When** el lote se interrumpe y Hirebar limpia sus pestañas, **Then** esa pestaña previa sigue abierta; solo se cierran las que aparecieron después de que el lote empezó.

### Edge Cases

- ¿Qué pasa si, para cuando Hirebar intenta cerrar una pestaña, la persona ya la cerró a mano? No debe fallar ni avisar de un error; simplemente no hay nada que cerrar.
- ¿Qué pasa si Chrome no está abierto en ese momento? No debe fallar ni intentar abrir Chrome solo para cerrarlo.
- ¿Qué pasa si el lote abrió pestañas en varias redes? Se cierran todas las que abrió ese lote.
- ¿Qué pasa si dos lotes corrieron en paralelo (por ejemplo contenido y empleo al mismo tiempo) y ambos quedan interrumpidos? Cada uno cierra solo las pestañas que abrió él, nunca las del otro.
- ¿Qué pasa si, mientras el lote corre, la persona abre por su cuenta una pestaña nueva en uno de los mismos sitios que el lote está usando? Es un caso límite aceptado: existe una posibilidad remota de que esa pestaña se cierre por error al limpiar un lote interrumpido (ver Assumptions).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Antes de iniciar un lote que usará Chrome, Hirebar MUST registrar qué pestañas de Chrome ya existían, para poder distinguir después cuáles son nuevas de ese lote.
- **FR-002**: Cuando Hirebar detiene un lote por pasarse de 1 hora, MUST cerrar las pestañas de Chrome que aparecieron después de que ese lote empezó y que corresponden a los sitios que ese lote usa.
- **FR-003**: Cuando Hirebar recupera un lote `running` tras un reinicio, MUST intentar el mismo cierre de pestañas, si Hirebar guardó el registro de FR-001 antes de caerse.
- **FR-004**: El cierre de pestañas MUST limitarse a pestañas nuevas desde que ese lote empezó y que coincidan con los sitios que ese lote usa: nunca una pestaña que ya existía antes de que el lote empezara, y nunca un sitio fuera de los que ese lote usa.
- **FR-005**: Si ya no queda ninguna pestaña que cerrar (la persona la cerró a mano, o Chrome no está abierto), Hirebar MUST continuar sin error visible para la persona.
- **FR-006**: Un lote que no abrió Chrome (no usa el navegador) nunca MUST intentar ninguna acción de cierre de pestañas.
- **FR-007**: El cierre de pestañas de un lote interrumpido MUST funcionar sin pedirle nada a la persona (ni permisos nuevos, ni confirmaciones) más allá de lo que Hirebar ya tiene concedido para automatizar Chrome.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Después de que un lote se detiene por timeout o se recupera tras una caída, no queda ninguna pestaña de ese lote abierta en Chrome.
- **SC-002**: Ninguna pestaña que la persona tenía abierta antes de que el lote empezara se cierra nunca como efecto de este cambio.
- **SC-003**: Con varios lotes interrumpidos a lo largo de varios días de uso normal, el número de pestañas y grupos de Chrome abiertos en cualquier momento no crece de forma indefinida.

## Assumptions

- Chrome no expone, por fuera de su propia extensión, ningún identificador de "grupo de pestañas": Hirebar solo puede distinguir pestañas sueltas por su id y su URL. Por eso la identificación de "qué es de este lote" se hace por descarte (pestaña nueva desde que empezó el lote + URL de un sitio que ese lote usa), no por pertenencia a un grupo. La persona aceptó explícitamente el riesgo remoto que esto implica: si abre por su cuenta una pestaña nueva en el mismo sitio que el lote está usando, en la ventana exacta de tiempo en que el lote corre, existe una posibilidad remota de que esa pestaña se cierre por error.
- Esta spec no cambia el límite de 1 hora ni la lógica de qué lote se recupera tras una caída; solo agrega el cierre de pestañas en esos dos puntos ya existentes.
- El cierre sigue aplicando aunque el lote haya tenido éxito parcial (algunas redes publicadas, otras no): lo que importa es que el proceso de la IA ya no sigue vivo para cerrar sus propias pestañas.
