# Feature Specification: Primeros clientes freelance

**Feature Branch**: `feature/HB-039-044-primeros-clientes-freelancer-sin-ingles`

**Created**: 2026-12-06

**Status**: Done

**Input**: Port de la spec 039 del fork de Victor (`VictorMMosqueraG/Hirebar`): sesiones de portal
cerradas sin avisar, radar freelance con frecuencia mínima alta y prioridad para perfiles sin
reseñas.

## Alcance portado

- Sección 0 de `instrucciones-freelance.md`: detectar sesión cerrada en Workana/Freelancer
  (motivo "SESION CERRADA", línea "URGENTE" en la respuesta final) y avisar respuestas de clientes
  pendientes antes de seguir.
- Sección "Mientras la persona no tenga reseñas": prioriza proyectos pequeños, recientes y con
  pocas propuestas, y limita el precio a 30–35% bajo el promedio.
- `Config.freelanceMinutes`: mínimo baja de 15 a 10 minutos, para llegar antes a proyectos nuevos.

## No portado

- Nada de la spec 039 de Victor relacionada con empleo (`JobRadar`/LinkedIn) se tocó: esa parte de
  su repo depende de cambios de paginación que no existen en este repo y quedan fuera de alcance.

## Success Criteria

- `ConfigTests.testMinimumIntervals` confirma `freelanceMinutes` baja a 10.
- Tests existentes de `FreelanceVerdictTests`/`RadarTests` siguen en verde.
