# Spec 081: Regla de CAPTCHA/login ausente en instrucciones-redes.md

## Problema

Dos lotes consecutivos del 2026-12-18 se quedaron corriendo la hora completa y los mató el timeout
de seguridad (`corridas.maximoMinutos`), los dos sin ninguna salida (código 143, `.txt`/`.log`
vacíos): `p-20261218-070746-8f07` (prospección) y, justo después, `r-20261218-080820-608e`
(`.social`, instrucciones-redes.md, busca vacantes publicadas en LinkedIn).

`instrucciones-prospeccion.md` ya tenía la regla de la spec 077 (si una página pide login o
CAPTCHA, saltarla y seguir). `instrucciones-redes.md` nunca la recibió: solo tenía la regla de
`HIREBAR_BROWSER_UNAVAILABLE` para cuando la extensión de Chrome no responde desde el inicio, que
no cubre el caso de LinkedIn mostrando un muro de login o un checkpoint a mitad de la búsqueda.

## Solución

`instrucciones-redes.md` agrega, igual que `instrucciones-prospeccion.md` desde la spec 077: si una
página pide iniciar sesión o resolver un CAPTCHA mientras busca, no esperarlo ni intentarlo, nunca
escribir contraseñas ni crear cuentas, saltar esa publicación y seguir con la siguiente.

## Fuera de alcance

- Por qué el lote de prospección (`p-...8f07`) se colgó la hora completa *con* la regla de la spec
  077 ya puesta: ver spec 082, que cubre el mecanismo de detección en vivo que la 077 dejó
  pendiente.
