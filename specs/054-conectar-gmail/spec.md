# Feature Specification: Conectar Gmail por OAuth nativo y enviar correos sin la IA

**Feature Branch**: `feature/HB-054-conectar-gmail`

**Created**: 2026-12-05

**Status**: Draft

**Input**: Hoy Hirebar envía los correos de prospección delegando en una IA de terminal que controla
Chrome manualmente, lo que gasta tokens y tiempo en un paso puramente mecánico. La persona quiere
conectar su cuenta de Gmail una sola vez desde Ajustes y que, desde ese momento, el envío real del
correo ya redactado y aprobado lo haga la API de Gmail directamente. LinkedIn y los portales
freelance siguen igual: solo cambia el envío de correos de prospección.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Conectar Gmail sin tocar código ni terminal (Priority: P1)

**Independent Test**: desde Ajustes → Correo (Gmail), con un Client ID y Client secret de un
proyecto propio de Google Cloud, al pulsar "Conectar Gmail" se abre el navegador del sistema, la
persona autoriza, y la pantalla muestra el correo conectado sin que la persona haya escrito ningún
comando.

**Acceptance Scenarios**:

1. **Given** Hirebar recién instalado, **When** la persona abre Ajustes → Correo (Gmail), **Then**
   ve los pasos para crear sus credenciales en Google Cloud Console y un botón para abrirla.
2. **Given** un Client ID y Client secret pegados, **When** la persona pulsa "Conectar Gmail",
   **Then** se abre su navegador en la pantalla de consentimiento de Google y, al autorizar, la
   pantalla de Ajustes pasa a mostrar el correo conectado.
3. **Given** una cuenta conectada, **When** la persona pulsa "Desconectar", **Then** Hirebar borra
   el token guardado y vuelve a pedir conectar.
4. **Given** credenciales inválidas o una autorización rechazada, **When** falla la conexión,
   **Then** la pantalla explica el motivo sin tecnicismos y deja reintentar.

### User Story 2 - Los correos de prospección se envían sin abrir el navegador de la IA (Priority: P1)

**Independent Test**: con Gmail conectado, al aprobar un lote de prospección desde Telegram, los
correos llegan a sus destinatarios reales sin que la IA de terminal abra Chrome, y la persona recibe
un resumen de cuántos se enviaron.

**Acceptance Scenarios**:

1. **Given** Gmail conectado y un lote de prospección aprobado, **When** Hirebar lo ejecuta,
   **Then** envía cada correo con el destinatario, asunto y texto exactos que la persona aprobó, sin
   invocar a la IA para ese paso.
2. **Given** un envío que falla (cuota de Google, token vencido, dirección invalida), **When**
   termina el lote, **Then** la persona recibe por Telegram cuántos correos sí se enviaron y cuántos
   no, y el registro de acciones queda igual de completo que si lo hubiera hecho la IA.
3. **Given** Gmail no está conectado, **When** se aprueba un lote de prospección, **Then** Hirebar
   avisa que falta conectar Gmail en Ajustes en vez de intentar enviar.
4. **Given** LinkedIn, Workana, Freelancer u otro portal, **When** corre cualquier tarea de esos
   agentes, **Then** su comportamiento no cambia: siguen usando la IA y el navegador como antes.

## Requirements *(mandatory)*

- **FR-001**: Ajustes tiene una sección "Correo (Gmail)" con los pasos para crear credenciales en
  Google Cloud Console, un botón para abrirla, campos para Client ID y Client secret, y un botón
  "Conectar Gmail".
- **FR-002**: Conectar abre el flujo de OAuth de Google (PKCE, loopback local) en el navegador del
  sistema; al autorizar, Hirebar guarda las credenciales necesarias en el Llavero de macOS y muestra
  el correo conectado.
- **FR-003**: Hirebar nunca guarda las credenciales de Google en archivos de configuración en texto
  plano, solo en el Llavero.
- **FR-004**: El modo de ejecución de prospección (`prospectingSend`) envía los correos aprobados
  llamando directamente a la API de Gmail, sin generar un prompt para la IA ni abrir su navegador.
- **FR-005**: Cada envío (hecho o descartado, y por qué) queda en el mismo registro de acciones que
  usa el resto de agentes, para que la verificación y la auditoría no distingan si envió la IA o la
  API.
- **FR-006**: Si Gmail no está conectado cuando toca ejecutar un lote de prospección, Hirebar lo
  reporta sin intentar enviar nada.
- **FR-007**: Ningún otro agente (LinkedIn, portales de empleo, portales freelance) cambia de
  comportamiento.

## Success Criteria *(mandatory)*

- **SC-001**: Con credenciales válidas, conectar Gmail desde Ajustes no requiere abrir una terminal
  ni editar ningún archivo.
- **SC-002**: Un lote de prospección aprobado con Gmail conectado llega a su destino sin que la IA
  abra el navegador para ese paso.
- **SC-003**: Un envío fallido queda registrado con su motivo y se refleja en la respuesta a la
  persona, sin detener los demás correos del lote.
- **SC-004**: Los agentes de LinkedIn y portales no muestran ningún cambio de comportamiento ni de
  texto tras este cambio.
