# Spec 072: Un fallo de notificación ya no descarta lotes en autoApprove

## Problema

Al revisar `lotes.json` se encontraron lotes freelance/empleo marcados `descartado` con ítems
"ENCAJA" que ya habían pasado todos los filtros de contenido, sin que se hubiera intentado ejecutar
nada:

1. **Condición de carrera Notifier/autoApprove.** `JobRadar.finish()`, `FreelanceRadar.finish()` y
   `Controller.offer()` disparan en paralelo (a) `Notifier.announce` (aviso async a Telegram) y (b)
   si el agente tiene `autoApprove: true`, un `Task` que llama `Controller.autoApprove(batch)`. Si
   el envío a Telegram falla (token/chat mal configurado, chunking de mensaje largo) antes de que el
   `Task` de autoApprove corra, y el batch sigue `.pending`, `Notifier.announce` lo marcaba
   `.discarded` — perdiendo ítems que sí encajaban sin dejar que `autoApprove` los ejecutara.
2. **Razón del estado final perdida.** El modelo `Batch` no tenía ningún campo para explicar por qué
   quedó en un estado distinto de `pending`/`running`: un descarte por decisión humana, uno por
   fallo técnico de notificación, y proyectos freelance que sí encajaban pero se quedaron sin cupo de
   plataforma, eran todos indistinguibles entre sí (y el segundo caso de cupo ni siquiera se
   anotaba: `FreelanceRadar` los descartaba de la lista final con un `continue` silencioso).

## Solución

1. `Notifier.announce` recibe un nuevo parámetro `autoApproving: Bool`. Si el envío falla y
   `autoApproving == true`, ya no se toca `status`: solo se loguea. Los call sites
   (`JobRadar.swift`, `FreelanceRadar.swift`, `ControllerResults.swift`) pasan la bandera `auto` que
   ya calculan para decidir si disparan `autoApprove`.
2. Nuevo campo `Batch.statusReason: String?`. Se puebla en los puntos donde antes se perdía la
   razón: fallo de notificación (caso manual, que sigue descartándose), descarte explícito por la
   persona (`AgentCommands.discard`), y proyectos freelance que encajaban pero no entraron por cupo
   de plataforma agotado (`FreelanceRadar`, que ahora anota cuántos y de qué plataforma en vez de
   perderlos con `continue`, y lo refleja también en el aviso de Telegram). `Controller.approve`
   incluye la razón al responder sobre un batch ya resuelto.

## Fuera de alcance

- Las reglas de filtrado de contenido (E1-E10 en `JobRules`, `FreelanceClassifier`) se revisaron
  regla por regla y no se encontraron bugs de lógica: el dominio del filtro de título (E5) sobre las
  demás reglas es consistente con el diseño (bloqueo amplio e intencional por palabra/empresa, no
  por stack). No se tocaron.
- Pausa por `ExecutionGuard` y agotamiento del cupo diario del agente: ya tienen su propio aviso;
  `statusReason` queda disponible para que los adopten después sin otro cambio de modelo.
