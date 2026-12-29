# Spec 084: Detección en vivo de lotes sin avance

## Problema

La spec 082 dejó documentado que, pese a las reglas de 'salta el CAPTCHA/login' (specs 077 y 081),
el 18 dic 2026 un lote de prospección y uno de redes volvieron a correr la hora completa sin avance
real y terminaron con código 143 y salida vacía. Revisando los logs del sistema del 27-28 dic 2026
(subsystem com.vmsoftware.hirebar), los 15 lotes de IA que corrieron en esa ventana de 2 días
terminaron los 15 forzados por el watchdog de 1 hora ('IA: lote ... superó 1 hora, se detiene'),
ninguno por terminar su trabajo. El problema no es la falta de la regla de texto (ya está en todas
las instrucciones desde 081), sino que Hirebar no tiene ninguna señal de progreso mientras el
proceso corre: no distingue 'está trabajando' de 'se quedó esperando algo indefinidamente' hasta que
se cumple la hora completa.

## Solución

Watchdog de inactividad basado en la actividad de stdout/stderr del proceso de IA (ya se redirigen
a archivo en `ClaudeCLI.makeProcess`, `Sources/HirebarAI/ClaudeCLI.swift:88-89,107-108`):

1. `AIRun` (puerto en `HirebarApplication/AIRunner.swift`) gana `var secondsSinceProgress:
   TimeInterval { get }`, calculado por el adaptador a partir de la fecha de modificación más
   reciente entre el archivo de salida y el de errores del lote.
2. `ProcessRun` (`HirebarAI/ProcessAIRunner.swift`) implementa esa propiedad leyendo los atributos
   del archivo; si no puede leerlos, se comporta como si hubiera avance (nunca corta por un error de
   lectura).
3. `EnginePolicy.Runs` (`HirebarApplication/EnginePolicy.swift`, `Resources/motor.json`) gana
   `inactividadMinutos` (10 por defecto) y `inactivityLimit: TimeInterval`.
4. `Controller.stopIfStuck()` (`HirebarApplication/Controller.swift`), que ya corre cada
   `policy.corridas.watchdog` (60 s), corta el lote si `secondsSinceProgress > inactivityLimit`,
   sin esperar a los 60 minutos, y deja en el log (`Log(agent:)`) la última línea no vacía de la
   salida como pista de dónde se quedó. Si el lote sigue avanzando, el límite de 1 hora
   (`policy.corridas.maximum`) sigue aplicando igual que hoy como respaldo.
5. `TestAIRunner.Run` (`Tests/HirebarUseCaseTests/TestAIRunner.swift`) gana un
   `secondsSinceProgress` controlable para las pruebas.

## Fuera de alcance

- No se agrega un heartbeat explícito que la IA deba escribir (`HIREBAR_PROGRESS` u otra marca): la
  señal es pasiva, basada en archivos que ya existen, sin pedirle nada nuevo a las instrucciones de
  los agentes.
- El límite total de 1 hora (`policy.corridas.maximum`) no se toca ni se acorta: sigue siendo el
  respaldo final para lotes que sí avanzan pero tardan mucho.
