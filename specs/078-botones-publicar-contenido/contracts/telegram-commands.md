# Contrato: comandos de Telegram — publicar contenido

Este contrato se escribe aquí primero y se refleja en `ARCHITECTURE.md` §4.2 antes de tocar código
(principio I de la constitución).

## Fila actual (`ARCHITECTURE.md` §4.2)

```text
| `post [cuenta]` · `post <cuenta> cambia <qué>` · `post <cuenta> salta` · `publica [cuenta]` | Contenido |
```

## Fila nueva

```text
| `post [cuenta]` · `post <cuenta> cambia <qué>` · `post <cuenta> salta` · `publica [cuenta]` (o los botones "Sí, publicar"/"No" cuando la cuenta no tiene "Publicar solo") | Contenido |
```

## Comportamiento

- `publicasi:<accountId>` (botón "Sí, publicar"): aprueba y publica esa cuenta, igual que
  escribir `publica <cuenta>`.
- `publicano:<accountId>` (botón "No"): no publica esa cuenta, igual que escribir
  `post <cuenta> salta`.
- Los botones solo aparecen cuando la cuenta tiene "Publicar solo" apagado; con "Publicar solo"
  prendido, Hirebar sigue publicando directo sin preguntar (sin cambios).
- Escribir `publica` (o `publica <cuenta>`) sigue funcionando igual, en paralelo a los botones.
- Si hay una publicación pendiente de aprobar para la cuenta identificada, `publica <red>` aprueba
  esa publicación pendiente sin importar si la red mencionada es de esa cuenta; el comando de
  reintento ("vuelve a subir lo último publicado solo en ciertas redes") solo se activa cuando no
  hay nada pendiente de aprobar.
- La respuesta del comando de reintento (éxito o "no encontré la última publicación") se manda al
  chat de Telegram donde se escribió el comando, no siempre al de redes.
- Bot atiende solo a la cuenta anclada (ADR-0005, sin cambios); botones de otra cuenta se ignoran
  igual que hoy.
