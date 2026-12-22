# Uso

## Galería de fondos

Al aplicar un fondo, la hoja central crece hasta ocupar la pantalla y se convierte en el fondo. En los demás monitores cae como una cortina. A la vez se calcula la paleta y se tiñe todo el escritorio.

- Formatos: JPEG, PNG, WebP, BMP, TIFF y GIF (primer fotograma). AVIF, HEIC y JXL si Pillow los admite en tu sistema.
- `R` o el botón de actualizar vuelven a leer las carpetas. También se hace al abrir la galería.
- El último fondo se recuerda. En **Ajustes › Fondos** puedes pedir uno al azar en cada inicio.

## Pantallas

**Ajustes › Pantalla** muestra tus monitores a escala; arrástralos para colocarlos. Solo ofrece los modos que declara cada monitor y las escalas que Hyprland acepta.

*Probar cambios* los aplica durante **15 segundos**. Si no confirmas, todo vuelve a como estaba. Quien lo restaura es un proceso aparte: funciona aunque te quedes sin imagen o se cierre la interfaz. `Super` `⇧` `⌫` lo deshace al momento. Hasta que confirmas no se guarda nada.

## Portapapeles y privacidad

`Super` `V` abre el historial. Escribe para buscar, `←` `→` filtran por tipo, `Intro` pega, `Supr` olvida un elemento.

- Por defecto el historial vive en memoria y **desaparece al cerrar la sesión**. Puedes guardarlo en disco desde Ajustes.
- No se guarda lo que un gestor de contraseñas marca como secreto, ni lo que se copia desde las aplicaciones excluidas, ni lo que parece una clave privada, un token conocido o un número de tarjeta.
- `Ctrl` `P` activa el modo privado: deja de guardar hasta que lo apagues.
- El botón de la papelera vacía el historial y elimina las miniaturas.
- La ventana del historial sale en negro en capturas y al compartir pantalla.

## Color

- **Del fondo**: la paleta sale de los colores de la imagen. **Paleta fija**: una de las seis de la casa.
- **Oscuro**, **Claro** o **Según el fondo** (claro si la imagen es luminosa).
- **Acento**: automático, uno de los colores del fondo o el tuyo en hexadecimal. Si no contrasta, se ajusta su luminosidad.

## Movimiento

*Completas*, *Serenas* (fundidos cortos, sin perspectiva ni parallax) o *Ninguna*.

## La orden `plisse`

| Orden | |
|---|---|
| `plisse wallpaper set RUTA` · `next` · `prev` · `random` | Cambia el fondo |
| `plisse theme dark` · `light` · `auto` · `toggle` | Modo |
| `plisse theme preset NOMBRE` · `wallpaper` | Origen del color |
| `plisse library [--force]` | Actualiza la biblioteca |
| `plisse open gallery` · `clipboard` · `launcher` · `control` · `session` · `settings [sección]` | Abre una pantalla |
| `plisse clip wipe` · `pause on` · `pause off` | Portapapeles |
| `plisse display confirm` · `revert` | Prueba de pantalla en curso |
| `plisse config [clave] [valor]` | Lee o cambia un ajuste |
| `plisse shell restart` | Reinicia la interfaz |
| `plisse doctor` | Revisa la instalación |
