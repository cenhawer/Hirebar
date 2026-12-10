# Spec 060: Forzar SIGKILL si el proceso de Claude no responde a terminate()

## Problema

`Controller.stopIfStuck()` detecta un lote que lleva corriendo más de `policy.corridas.maximum`
(1 hora) y llama a `run.stop()`, que hasta ahora solo hacía `process.terminate()` (envía
SIGTERM). El 8 de diciembre, el lote `e-20261208-032212-b13b` (Empleo) quedó corriendo desde las
03:22 y el watchdog repitió "lleva más de 1 hora, se detiene" cada vez que el programador
corría (04:23, 04:33, 05:10, 05:50, 06:25, 07:07, 07:48, 08:33, 09:09, 09:56) sin que el proceso
muriera nunca: `process.isRunning` seguía en `true`.

Mientras el lote zombie ocupaba `running`, las tareas programadas de Empleo y Freelance (redes,
portales, seguimiento) de las horas siguientes se registraban en el log ("Programador: Empleo ·
X de las Y h") pero nunca llegaban a ejecutarse: `runNext()` no se dispara hasta que `running ==
nil`. En los logs del sistema de esas horas se ven más de 1.200 respuestas HTTP 429 (Too Many
Requests) del proceso `Hirebar`, señal de que el subproceso de Claude (o algo que invoca)
estaba atascado en reintentos de red sin que SIGTERM lo interrumpiera.

## Solución

`ProcessRun.stop()` sigue mandando `process.terminate()` primero (para el caso normal, donde el
proceso sí responde a SIGTERM). Si 10 segundos después el proceso sigue vivo, se le manda
`SIGKILL` directamente con `kill(pid, SIGKILL)`, que el proceso no puede ignorar ni diferir.
`killScheduled` evita programar más de un temporizador de `SIGKILL` por corrida aunque
`stopIfStuck()` siga llamando a `stop()` en cada ciclo del programador.

## Criterios de aceptación

- SC-001: un proceso que responde a SIGTERM termina de inmediato, sin esperar los 10 segundos.
- SC-002: un proceso que no muere con SIGTERM (por ejemplo, porque SIGTERM se entrega solo al
  grupo de procesos y el proceso bloqueado queda igual) se mata con SIGKILL a los 10 segundos.
- SC-003: llamar a `stop()` varias veces sobre la misma corrida no programa más de un
  temporizador de `SIGKILL`.

## Fuera de alcance

Investigar por qué el subproceso llegó a recibir más de 1.200 respuestas 429 esa madrugada (sea
límite de uso de la cuenta de Claude, o de alguna API externa que llama Hirebar). Ese análisis
queda para una spec aparte si se repite.
