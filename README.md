**Español** · [English](README.en.md)

# Plissé

**Un escritorio de papel y tela plisada para Arch Linux y Hyprland.**

*Lo activo se despliega; lo demás permanece plegado.*

![Galería de fondos](docs/img/galeria.jpg)

Plissé es un entorno completo: barra, galería de fondos, ajustes, portapapeles, reproductor, notificaciones, rendimiento, energía, lanzador, selector de archivos, calendario, sesión y bloqueo, con Kitty, Dolphin y la pantalla de entrada (SDDM) vestidos con el mismo material. Superficies mate, luz rasante, tipografía de libro y un solo gesto para todo: desplegar.

| | |
|---|---|
| ![Kitty y Dolphin en oscuro](docs/img/escritorio-oscuro.jpg) | ![Kitty y Dolphin en claro](docs/img/escritorio-claro.jpg) |
| **Oscuro.** Kitty y Dolphin toman los colores del fondo | **Claro.** Su propia paleta, no una inversión |
| ![Notificaciones](docs/img/notificaciones.jpg) | ![Rendimiento](docs/img/rendimiento.jpg) |
| **Notificaciones.** Un sobre por aplicación, con su carta dentro | **Rendimiento.** Cada arco que se levanta es un 10 % de trabajo |
| ![Energía en Rendimiento](docs/img/energia.jpg) | ![Energía en Ahorro](docs/img/energia-claro.jpg) |
| **Energía.** En Rendimiento, el molinillo se despliega entero y gira | **Energía.** En Ahorro se recoge y pierde el color |
| ![Abrir archivos](docs/img/archivos.jpg) | ![Guardar un archivo](docs/img/archivos-claro.jpg) |
| **Selector de archivos.** El que abren las aplicaciones, con vista previa | **Guardar.** Con los colores del fondo y a la medida de la pantalla |
| ![Reproductor](docs/img/reproductor.jpg) | ![Portapapeles](docs/img/portapapeles.jpg) |
| **Reproductor.** El borde plisado mide la canción | **Portapapeles.** Texto, imágenes, enlaces y colores |
| ![Lanzador](docs/img/lanzador.jpg) | ![Tocador](docs/img/tocador.jpg) |
| **Aplicaciones.** Escribe y abre | **Tocador.** Calendario, interruptores, sonido y micrófono |
| ![Sesión](docs/img/sesion.jpg) | ![Captura de pantalla](docs/img/captura.jpg) |
| **Sesión.** Cinco puertas; se abre la elegida | **Capturas.** Una copia en papel, lista para abrir |
| ![Pantalla de entrada](docs/img/entrada.jpg) | ![Bloqueo](docs/img/bloqueo.jpg) |
| **Entrada (SDDM).** Con tu fondo y tu paleta | **Bloqueo.** La misma puerta, cerrada |

### Ajustes

Nueve secciones en un acordeón: pantalla, conectividad, sonido, fondos, apariencia, aplicaciones, portapapeles, atajos y touchpad, y acerca de.

| | |
|---|---|
| ![Apariencia](docs/img/ajustes.jpg) | ![Pantalla](docs/img/pantallas.jpg) |
| ![Conectividad](docs/img/conectividad.jpg) | ![Sonido](docs/img/sonido.jpg) |
| ![Aplicaciones predeterminadas](docs/img/aplicaciones.jpg) | ![Acerca de](docs/img/acerca.jpg) |

## Instalar

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh | bash
```

El instalador enseña primero **todo** lo que va a hacer y espera tu respuesta. Para ver el plan sin instalar nada:

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh | bash -s -- --dry-run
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

Solo dos cosas viven fuera de tu carpeta personal, y por eso piden permiso de administrador:

- **La pantalla de entrada.** Si no tienes ninguna, el instalador pone SDDM y pregunta antes de activarlo. Con `--no-sddm` se salta.
- **El permiso para monitores externos**, que permite cambiar su brillo por el cable y el rango RGB. Son [cinco archivos pequeños](docs/arquitectura.md#archivos-en-tu-sistema). Con `--no-monitor` se salta.

Las copias quedan en `~/.local/state/plisse/backups/` (la de SDDM, en `/var/lib/plisse/copias/`) y no se borran nunca. Repetir la instalación no duplica nada, y si algo falla al copiar, se deshace todo.

### Actualizar

Vuelve a ejecutar el instalador. Copia lo nuevo y **retira lo que Plissé ya no usa**, también lo que quedara de versiones antiguas. Si habías editado alguno de esos archivos, no se borra: se aparta en las copias. Tus ajustes, tus fondos y `user.lua` no se tocan.

### Desinstalar

```bash
plisse uninstall
```

Lo quita todo: sus archivos, ajustes, historial y caché, y **los paquetes que instaló, con sus dependencias**. Devuelve lo que tenías y aparta (sin borrar) lo que hayas editado. Antes de empezar enseña la lista completa y espera tu respuesta.

- Se quedan los paquetes que ya tenías, los que ahora necesita otro programa y, si otra persona del equipo usa Plissé, todos.
- Se quedan también tus fondos, tus capturas y las copias de seguridad de tus archivos.
- Con `--no-packages` no se toca ningún paquete.

## Atajos

| Teclas | |
|---|---|
| `Super` `W` | Galería de fondos |
| `Super` `V` | Portapapeles |
| `Super` `R` | Reproductor |
| `Super` `N` | Notificaciones |
| `Super` `P` | Rendimiento del equipo |
| `Super` `K` | Perfil de energía: ahorro, equilibrado o rendimiento |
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
| `Super` `F` | Maximizar |
| `Super` `⇧` `⌫` | Deshacer una prueba de pantalla |

La lista completa está en **Ajustes › Atajos y touchpad**, leída de Hyprland en vivo, así que incluye los tuyos, con el nombre que les pongas en `description`.

En la galería: `←` `→` eligen, `↑` `↓` cambian de colección, `Intro` aplica, `Espacio` prueba sin cerrar, `F` marca favorito, `Esc` cierra. También con ratón, rueda y arrastre.

## Tus fondos

Van en `~/Imágenes/Wallpapers` (la carpeta de imágenes de tu sistema). Cada subcarpeta es una colección. Puedes cambiar la ruta o añadir más en **Ajustes › Fondos**. Los archivos dañados se omiten y se indica por qué.

## Personalizar

- Lo visual, en **Ajustes**.
- Wi-Fi, cable, VPN y Bluetooth, en **Ajustes › Conectividad**.
- Salida, micrófono, equilibrio y volumen de cada aplicación, en **Ajustes › Sonido**.
- Cómo suenan los avisos, cuánto y por qué aplicaciones, en **Ajustes › Sonido › Avisos**.
- Qué programa abre cada cosa, y con qué ventana se eligen los archivos, en **Ajustes › Aplicaciones**.
- Desplazarse con dos dedos o por el borde del touchpad, y en qué sentido, en **Ajustes › Atajos y touchpad**.
- Hyprland, en `~/.config/hypr/user.lua`: se carga al final y siempre manda.
- Kitty, en `~/.config/kitty/kitty.conf`, entre los dos bloques de Plissé.
- Todo lo de la interfaz también se puede hacer desde la terminal: `plisse --help`.

Si algo no va bien:

```bash
plisse doctor
```

## Documentación

- [Uso](docs/uso.md): ajustes, pantallas, conectividad, sonido, notificaciones, rendimiento, energía, archivos, touchpad, portapapeles, privacidad y orden `plisse`.
- [Diseño](docs/diseno.md): la idea, la forma, el movimiento y el color.
- [Arquitectura](docs/arquitectura.md): piezas, flujo, tecnologías elegidas y descartadas, desarrollo.
- [Limitaciones](docs/limitaciones.md): lo que no se puede hacer, y qué se hace en su lugar.

## Créditos

Desarrollado por [Vryxil](https://github.com/Vryxil). Construido sobre [Hyprland](https://hypr.land), [Quickshell](https://quickshell.org), [cliphist](https://github.com/sentriz/cliphist), [Kitty](https://sw.kovidgoyal.net/kitty/) y [Dolphin](https://apps.kde.org/dolphin/). Tipografías Newsreader (Production Type), Hanken Grotesk (Alfredo Marco Pradil) y DM Mono (Colophon Foundry). Los fondos incluidos y los iconos son propios.

## Licencia

Copyright © 2026 Vryxil.

Plissé es software libre bajo la [GNU General Public License, versión 3](LICENSE) (GPL-3.0). Puedes usarlo, estudiarlo, modificarlo y compartirlo; si distribuyes una versión modificada, debe llevar esta misma licencia e incluir su código. Se ofrece sin ninguna garantía.

La licencia cubre el código, los iconos, los fondos y los sonidos. Las tipografías de `share/fonts` conservan la suya, SIL Open Font License 1.1, incluida junto a ellas.
