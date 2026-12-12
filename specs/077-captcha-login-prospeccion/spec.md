# Spec 077: Regla de CAPTCHA/login ausente en prospección

## Problema

Un lote de prospección (`p-20261211-074920-a0ba`) se quedó corriendo una hora completa y lo mató el
timeout de seguridad (`corridas.maximoMinutos`). Casi todas las demás tareas que navegan con Claude
in Chrome (`instrucciones-empleo.md`, `instrucciones-freelance.md`,
`instrucciones-portales-empleo.md`, `instrucciones-portales-freelance.md`,
`instrucciones-seguimiento-envio.md`, `instrucciones-contenido-publicar.md`,
`instrucciones-linkedin-publicar.md`) le dicen a la IA qué hacer si una página pide iniciar sesión o
resolver un CAPTCHA: saltarla y marcar el elemento como pendiente. `instrucciones-prospeccion.md` (que
navega LinkedIn, Instagram y los sitios de las empresas buscando un correo público) y
`instrucciones-prospeccion-envio.md` (que usa Gmail para enviar) nunca tenían esa regla, así que si
alguna de esas páginas mostraba un muro de login o un CAPTCHA a mitad de la búsqueda, la IA no tenía
instrucción de qué hacer y se quedaba esperando sin ningún límite propio hasta el timeout de 1 hora.

## Solución

`instrucciones-prospeccion.md` (sección "Límites") e `instrucciones-prospeccion-envio.md` (regla 2)
agregan la misma instrucción que ya tienen las demás tareas: si una página o Gmail pide iniciar
sesión o un CAPTCHA, no esperarlo ni intentarlo, nunca escribir contraseñas ni crear cuentas, saltar
ese elemento (o la empresa) y seguir con el siguiente.

## Fuera de alcance

- No se agregó ningún mecanismo de detección en vivo (leer la salida del proceso mientras corre):
  con la instrucción puesta, la IA no debería llegar a quedarse esperando; si volviera a pasar, ahí
  sí valdría la pena ese mecanismo, con la señal `HIREBAR_BROWSER_UNAVAILABLE` como referencia.
