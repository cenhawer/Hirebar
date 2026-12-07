# Feature Specification: Dejar solo reglas de agente en las instrucciones de empleo

**Feature Branch**: `feature/HB-047-instrucciones-agente`

**Created**: 2026-12-06

**Status**: Done

**Input**: Tercera y última sub-entrega de la spec `047-embudo-alineado` del fork de Victor (commit `be53453`):
tras unificar el motor de reglas (sub-entrega 1) y el periodo de verificación en modo sombra (sub-entrega 2), las
instrucciones que lee el agente de IA al postular (`instrucciones-empleo.md`) seguían pidiéndole repetir el
mismo filtrado que ya hace el escáner ("abre la vacante y lee los requisitos excluyentes... descarta: aviso en
inglés..."), con motivos de descarte en prosa libre sin relación con las reglas E1-E10/A1-A4 del motor. Esto
duplicaba trabajo y hacía imposible contar los "fallos del escáner" (sub-entrega 2) de forma consistente, porque
el agente no usaba el prefijo de regla en sus motivos.

## Alcance portado

- `Resources/inicial/instrucciones-empleo.md`: se reemplazó la sección "Antes de postular" (que pedía repetir el
  filtrado) por "Los únicos motivos para no postular", con las 4 reglas de agente A1-A4 (cuenta externa,
  pregunta eliminatoria, inglés obligatorio en el formulario, cerrada o repetida) y sus motivos con prefijo de
  regla exacto ("A1: cuenta externa", etc.), que es lo que `AgentDiscard.classify`/`JobRule.leading` (ya
  existentes desde la sub-entrega 1) necesitan para distinguir un descarte de agente de un fallo del escáner. Se
  agregó también la instrucción de marcar con "E_: motivo" cualquier cosa que el agente note que el escáner
  debió descartar (para que cuente como fallo del escáner, no como descarte de agente). Se conservaron las
  secciones propias de este código que no existen en el fork de Victor en este punto (Navegador: una pestaña por
  sitio; 2b. Borradores de correo).
- `Resources/inicial/instrucciones-semanal.md`: el análisis semanal ahora pide una tabla de descartes por regla
  (E1-E10 del escáner, A1-A4 del agente, usando las claves `descarte_E*`/`descarte_A*` que la sub-entrega 2 ya
  agrega a las métricas) y reportar los fallos del escáner (`fallosEscaner`) con meta cero.
- `Sources/HirebarStorage/Paths.swift`: se registró el hash de la versión anterior de ambos archivos en
  `previousVersions`, para que una instalación que ya los tenga en su workspace reciba el reemplazo automático
  (si la persona no los editó a mano).

## No portado (fuera de alcance de esta sub-entrega)

- La migración de esquema `AlignedFunnelUpgrade`/`WorkspaceMigration` del fork de Victor (subir
  `maxYearsRequired` de 5 a 6 en un `perfil-busqueda.json` ya desplegado, y reemplazar un texto de antigüedad en
  `perfil.md`): no aplica aquí porque Hirebar todavía no está instalado en ningún dispositivo real de la persona
  (confirmado: no hay `perfil-busqueda.json` desplegado) y los valores por defecto de este repositorio ya tienen
  `maxYearsRequired = 6` desde la sub-entrega 1. Portar esa migración habría sido código sin ningún caso de uso
  real que ejercitarlo.

## Success Criteria

- `scripts/strings.sh` sin cambios (las instrucciones no son texto localizable de la app).
- Revisión manual de que `instrucciones-empleo.md` usa el prefijo de regla exacto ("A1:", "A2:", "A3:", "A4:")
  en cada motivo de descarte de agente, consistente con `JobRule.leading`/`AgentDiscard.classify`.
