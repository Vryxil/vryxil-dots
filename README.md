# Plissé

**Un escritorio de papel y tela plisada para Arch Linux y Hyprland.**

*Lo activo se despliega; lo demás permanece plegado.*

![Galería de fondos](docs/img/galeria.jpg)

Plissé es un entorno completo: barra, galería de fondos, ajustes, portapapeles, reproductor, notificaciones, rendimiento, lanzador, calendario, sesión y bloqueo, con Kitty, Dolphin y la pantalla de entrada (SDDM) vestidos con el mismo material. Superficies mate, luz rasante, tipografía de libro y un solo gesto para todo: desplegar.

| | |
|---|---|
| ![Oscuro](docs/img/escritorio-oscuro.jpg) | ![Claro](docs/img/escritorio-claro.jpg) |
| ![Portapapeles](docs/img/portapapeles.jpg) | ![Ajustes](docs/img/ajustes.jpg) |
| ![Reproductor](docs/img/reproductor.jpg) | ![Pantalla de entrada](docs/img/entrada.jpg) |
| ![Notificaciones](docs/img/notificaciones.jpg) | ![Rendimiento](docs/img/rendimiento.jpg) |
| ![Tocador](docs/img/tocador.jpg) | ![Sonido](docs/img/sonido.jpg) |

## Instalar

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh)
```

El instalador enseña primero **todo** lo que va a hacer y espera tu respuesta. Para ver el plan sin instalar nada:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh) --dry-run
```

Si prefieres leer el código antes:

```bash
git clone https://github.com/Vryxil/vryxil-dots.git ~/plisse && ~/plisse/install.sh
```

Necesita Arch Linux (o derivada) y Hyprland 0.55 o posterior; si Hyprland no está, lo instala. Todos los paquetes salen de los repositorios oficiales. Si tienes `paru` o `yay`, los usa.

### Qué pasa con lo que ya tienes

| Archivo | Qué hace Plissé |
|---|---|
| `~/.config/hypr/hyprland.conf` | No se toca. Hyprland da prioridad al nuevo `hyprland.lua`. |
| `~/.config/hypr/hyprland.lua` | Se avisa, se copia y se sustituye. |
| `~/.config/hypr/user.lua` | Se crea una vez, con tu teclado. Después es solo tuyo. |
| `~/.config/kitty/kitty.conf` | Se conserva. Se añaden dos `include` marcados. |
| `~/.config/kdeglobals` | Solo cambian las claves de tema. Las anteriores se guardan. |
| `~/.config/dolphinrc` | Solo se crea si no existe. |
| `~/.config/mimeapps.list` | Las carpetas se abren con Dolphin si no habías elegido otro. Lo demás, solo cuando lo elijas. |
| `/etc/sddm.conf` | Si ya elige un tema, se copia y cambia solo esa línea. |
| Otra pantalla de entrada (GDM, LightDM, ly…) | No se toca, salvo que lo pidas con `--sddm`. |

La pantalla de entrada es lo único que vive fuera de tu carpeta personal, así que ese paso pide permiso de administrador. Si no tienes ninguna, el instalador pone SDDM y pregunta antes de activarlo. Con `--no-sddm` se salta esta parte.

Las copias quedan en `~/.local/state/plisse/backups/` (la de SDDM, en `/var/lib/plisse/copias/`) y no se borran nunca. Repetir la instalación no duplica nada, y si algo falla al copiar, se deshace todo.

### Desinstalar

```bash
plisse uninstall
```

Quita lo de Plissé, devuelve lo que tenías y aparta (sin borrar) lo que hayas editado. Con `--purge` borra también ajustes, historial y caché.

## Atajos

| Teclas | |
|---|---|
| `Super` `W` | Galería de fondos |
| `Super` `V` | Portapapeles |
| `Super` `R` | Reproductor |
| `Super` `N` | Notificaciones |
| `Super` `P` | Rendimiento del equipo |
| `Super` `Espacio` | Aplicaciones |
| `Super` `A` | Tocador: calendario, interruptores, sonido y micrófono |
| `Super` `,` | Ajustes |
| `ImprPant` · `Super` `ImprPant` | Capturar la pantalla · la ventana activa |
| `Super` `⇧` `S`, `Super` `C` o `⇧` `ImprPant` | Capturar una zona |
| `Super` `S` · `Super` `Alt` `S` | Abrir el cajón · guardar en él la ventana |
| `⇧` + teclas de volumen | Subir, bajar o silenciar el micrófono |
| `Super` `⇧` `P` | Fijar la ventana encima en todos los escritorios |
| `Super` `Esc` | Salir, suspender o apagar |
| `Super` `L` | Bloquear |
| `Super` `⇧` `T` | Claro u oscuro |
| `Super` `⇧` `W` | Fondo al azar |
| `Super` `Intro` · `E` · `Q` | Terminal · Archivos · Cerrar ventana |
| `Super` `⇧` `⌫` | Deshacer una prueba de pantalla |

La lista completa está en **Ajustes › Atajos**, leída de Hyprland en vivo, así que incluye los tuyos.

En la galería: `←` `→` eligen, `↑` `↓` cambian de colección, `Intro` aplica, `Espacio` prueba sin cerrar, `F` marca favorito, `Esc` cierra. También con ratón, rueda y arrastre.

## Tus fondos

Van en `~/Imágenes/Wallpapers` (la carpeta de imágenes de tu sistema). Cada subcarpeta es una colección. Puedes cambiar la ruta o añadir más en **Ajustes › Fondos**. Los archivos dañados se omiten y se indica por qué.

## Personalizar

- Lo visual, en **Ajustes**.
- Wi-Fi, cable, VPN y Bluetooth, en **Ajustes › Conectividad**.
- Salida, micrófono, equilibrio y volumen de cada aplicación, en **Ajustes › Sonido**.
- Qué programa abre cada cosa, en **Ajustes › Aplicaciones**.
- Hyprland, en `~/.config/hypr/user.lua`: se carga al final y siempre manda.
- Kitty, en `~/.config/kitty/kitty.conf`, entre los dos bloques de Plissé.
- Todo lo de la interfaz también se puede hacer desde la terminal: `plisse --help`.

Si algo no va bien:

```bash
plisse doctor
```

## Documentación

- [Uso](docs/uso.md): ajustes, pantallas, conectividad, sonido, notificaciones, rendimiento, portapapeles, privacidad y orden `plisse`.
- [Diseño](docs/diseno.md): la idea, la forma, el movimiento y el color.
- [Arquitectura](docs/arquitectura.md): piezas, flujo, tecnologías elegidas y descartadas, desarrollo.
- [Limitaciones](docs/limitaciones.md): lo que no se puede hacer, y qué se hace en su lugar.

## Créditos

Desarrollado por [Vryxil](https://github.com/Vryxil). Construido sobre [Hyprland](https://hypr.land), [Quickshell](https://quickshell.org), [cliphist](https://github.com/sentriz/cliphist), [Kitty](https://sw.kovidgoyal.net/kitty/) y [Dolphin](https://apps.kde.org/dolphin/). Tipografías Newsreader (Production Type), Hanken Grotesk (Alfredo Marco Pradil) y DM Mono (Colophon Foundry). Los fondos incluidos y los iconos son propios.

## Licencia

Copyright © 2026 Vryxil.

Plissé es software libre bajo la [GNU General Public License, versión 3](LICENSE) (GPL-3.0). Puedes usarlo, estudiarlo, modificarlo y compartirlo; si distribuyes una versión modificada, debe llevar esta misma licencia e incluir su código. Se ofrece sin ninguna garantía.

La licencia cubre el código, los iconos y los fondos. Las tipografías de `share/fonts` conservan la suya, SIL Open Font License 1.1, incluida junto a ellas.
