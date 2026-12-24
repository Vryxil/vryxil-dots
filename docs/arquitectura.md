**Español** · [English](en/architecture.md)

# Arquitectura

```
install.sh · uninstall.sh   entrada; preparan Python y delegan en installer/
installer/plisse_setup/     plan, copias, registro, marcha atrás, presentación
bin/plisse                  lanzador de la orden
lib/plisse/                 motor en Python (biblioteca estándar, Pillow y PyGObject)
  color/                      OKLCH, extracción, paleta y paletas fijas
  targets/                    Hyprland, Kitty, KDE/Dolphin, hyprlock, GTK, SDDM
  library · display · clipboard · theme · icons · apps · settings · doctor · cli
  link · pairing              radios, redes ocultas, VPN y códigos de Bluetooth; las listas las da Quickshell
  sound · perf                tarjetas, conectores y pruebas de sonido; sensores, gráfica y aplicaciones que más gastan
  files · portal              selector de archivos: carpetas, búsqueda y miniaturas; la petición de cada aplicación
  touchpad                    dos dedos o el borde, y el sentido
  energy                      quién lleva los perfiles de energía y cambiarlos
  brightness.sh               atenuar por inactividad y teclas de brillo cuando la interfaz no está en marcha
  ddc                         brillo de monitores externos por el cable de vídeo (DDC/CI)
  process                     ata los ayudantes a la interfaz: si ella se cierra, aunque sea de golpe, ellos también
  drm                         qué declara cada monitor y rango RGB; también es la orden de administrador que lo cambia
  greeter_root · monitor_root lo que se instala como administrador (SDDM · permisos para monitores)
shell/                      interfaz en QML para Quickshell
  core/                       estado: tema, ajustes, movimiento, audio, música, avisos…
  design/                     sistema de diseño: Sheet, Pleat, Button, Toggle…
  surfaces/                   pantallas: Gallery, Settings, Clipboard, Player, Bar…
  sounds/                     los cuatro sonidos de los avisos
  shaders/                    pliegue, hoja, tela, escenario, nicho, molinillo, sobre, carta (GLSL y .qsb compilado)
config/                     hypr/, kitty/, dolphin/, portal/, sddm/
share/                      fondos, tipografías, iconos y tema de sonido
tools/                      generadores de iconos, fondos y sonidos
tests/                      pruebas y tests/check.sh
```

## Cómo fluye un cambio de fondo

1. La galería ejecuta `plisse wallpaper set RUTA`.
2. El motor valida la imagen y escribe `wallpaper.json`. Si no sirve, no cambia nada.
3. Calcula la paleta, escribe `palette.json` y avisa a cada destino:
   - **Hyprland**: `generated/theme.lua` y aplicación en vivo con `hyprctl eval`, sin recargar.
   - **Kitty**: `colors.conf` y `SIGUSR1`. Repinta las ventanas abiertas.
   - **Dolphin y Qt**: esquema de color, iconos, `kdeglobals` y aviso por D-Bus. Repinta en vivo.
   - **hyprlock** y **GTK**: archivo de colores y modo claro u oscuro.
   - **SDDM**: copia ligera del fondo y paleta en `/var/lib/plisse/greeter/USUARIO/`.
4. La interfaz vigila esos dos archivos y anima la transición.

Cada destino falla por separado y su resultado queda en `theme-report.json`, que lee `plisse doctor`. La interfaz no decide colores ni toca configuraciones: solo llama a la orden. Por eso todo lo que hace se puede hacer también desde la terminal.

## Archivos en tu sistema

| Ruta (respetan las variables XDG) | |
|---|---|
| `~/.local/share/plisse/` | Interfaz, motor y fondos |
| `~/.config/plisse/settings.json` | Ajustes |
| `~/.config/hypr/plisse/` | Configuración de Hyprland; `generated/` se reescribe |
| `~/.local/state/plisse/` | Fondo actual, paleta, favoritos, registro y copias |
| `~/.local/share/xdg-desktop-portal/` · `dbus-1/services/` | Tres archivos que presentan el selector de archivos a las aplicaciones |
| `~/.local/share/icons/Plisse/` · `Plisse-TEMA/` | Carpetas plisadas, solas o combinadas con otro tema (enlaces, no copias) |
| `~/.local/share/sounds/Plisse/` | Tema de sonido para los demás programas |
| `~/.cache/plisse/` | Vistas previas; se puede borrar |
| `$XDG_RUNTIME_DIR/plisse/` | Historial del portapapeles de la sesión |

Fuera de tu carpeta personal, para la pantalla de entrada:

| Ruta | |
|---|---|
| `/usr/share/sddm/themes/plisse/` | El tema. Es código, así que pertenece al administrador |
| `/etc/sddm.conf.d/zz-plisse.conf` | Elige el tema |
| `/etc/X11/xorg.conf.d/90-plisse-teclado.conf` | Tu teclado, solo si el del sistema es otro y aceptas igualarlos |
| `/var/lib/plisse/greeter/USUARIO/` | Tu fondo, tu paleta y tu retrato. Es tuya: `plisse` escribe ahí sin permisos |
| `/var/lib/plisse/sddm.json` · `copias/` | Lo que había antes, para devolverlo |

Y para manejar monitores externos (con `--no-monitor` no se instala):

| Ruta | |
|---|---|
| `/etc/modules-load.d/plisse-monitor.conf` | Carga `i2c-dev`, la puerta para hablar con el monitor |
| `/etc/udev/rules.d/70-plisse-monitor.rules` | Permite usarla a quien tiene la sesión abierta, y solo en los buses de la gráfica |
| `/usr/lib/plisse/screen-range` | La orden que cambia el rango RGB |
| `/usr/share/polkit-1/actions/org.plisse.monitor.policy` | Permite esa orden sin contraseña, solo a quien está sentado delante |
| `/var/lib/plisse/monitor.json` | Quién lo usa, para retirarlo cuando no quede nadie |

El tema no tiene una segunda copia del diseño: el instalador lo monta con las piezas de `shell/design`, los sombreadores y los bloques marcados como compartidos en `shell/core/Theme.qml` y `Motion.qml`. Lo que escribe cada persona son datos (una imagen y una lista de valores), nunca código que vaya a ejecutar SDDM.

## Rango RGB

Hyprland no lo ofrece y el núcleo solo se lo acepta a quien controla la pantalla. `screen-range` toma prestado un instante el descriptor de Hyprland (`pidfd_getfd`), cambia la propiedad *Broadcast RGB* y termina. Solo mira procesos de quien la llama, solo admite tres valores y no acepta rutas. El cambio pasa por la misma prueba de 15 segundos que los demás ajustes de pantalla.

## Selector de archivos

Las aplicaciones piden los archivos a `xdg-desktop-portal`, y `hyprland-portals.conf` le dice que esa parte la atiende Plissé. D-Bus arranca entonces `plisse portal`, que lee las carpetas, busca, hace las miniaturas y decide; la interfaz solo dibuja. Hablan por un socket, una línea JSON por mensaje. A los dos minutos sin trabajo el proceso se cierra.

Nadie se queda sin elegir: si la interfaz no está, no contesta en dos segundos y medio o se cae con la ventana abierta, la misma petición pasa al selector de GTK. Y si falta `python-gobject`, el instalador no lo anuncia. Tu propio `~/.config/xdg-desktop-portal/hyprland-portals.conf`, si lo tienes, manda.

## Actualizar

El instalador apunta cada archivo que copia y su huella. Al repetirlo retira los que la versión nueva ya no trae si siguen como los dejó, y aparta en las copias los que hayas cambiado. En sus propias carpetas busca también lo que el registro no sabe: cachés de Python de módulos que ya no existen o de otra versión de Python, y archivos a medio escribir de una instalación interrumpida. Los paquetes que instaló y ya no usa los ofrece para quitar, solo si nada más depende de ellos.

## Procesos

En una sesión hay **una** instancia de Quickshell, un vigilante del portapapeles con dos `wl-paste`, `hypridle` y el agente de permisos. Todos comprueban si ya existen antes de arrancar. El que atiende los códigos de Bluetooth solo vive mientras su pestaña está abierta. Lo mismo hacen `plisse sound watch` y `plisse perf watch`, que miden solo mientras se mira **Sonido** o **Rendimiento**. `plisse ddc serve` atiende los monitores externos: arranca con la primera orden de brillo y se cierra a los 20 segundos de no usarse. Mientras vive no despierta: espera órdenes, y de una ráfaga se queda con la última, para no saturar el cable. Hyprland lanza los fijos una vez por sesión, no en cada recarga.

Los avisos en espera tampoco preguntan. La pantalla completa la cuentan las propias ventanas, y para el bloqueo `plisse lock` da su número de proceso, que `hyprlock` hereda, y un `waitpid` duerme hasta que termina. Las salidas de sonido nuevas solo se miran durante la espera. Se callan con `softMute`, que es aparte del silencio del mezclador y WirePlumber no guarda.

El sonido de un aviso es un `pw-cat` que nace y muere con él: no hay ningún reproductor en marcha. El servidor de notificaciones anuncia que sabe sonar (`sound`), y quien lo entiende le deja hacerlo. Para no doblar a las demás, `core/Chime.qml` oye a PipeWire decir qué salidas se abren y se cierran; las que suenan solas quedan en `sounds.json`. El instalador reparte los mismos archivos como tema de sonido freedesktop en `~/.local/share/sounds/Plisse`, que se elige en `gsettings` y en `kdeglobals`.

El Bluetooth apagado se recuerda con `rfkill`: systemd guarda ese bloqueo al apagar y lo repone al arrancar, antes de que BlueZ encienda nada.

En reposo no queda ningún temporizador que mida nada: Rendimiento lee `/proc` cada dos segundos, pero solo mientras está abierto. Todo Plissé, sin tocarlo, gasta alrededor del 0,1 % de un núcleo.

Una animación continua obliga a redibujar la pantalla entera sesenta veces por segundo, por pequeña que sea. Por eso los arcos de Rendimiento no se animan a la frecuencia de la pantalla: con cada lectura avanzan en seis pasos y se paran, y las cifras de la interfaz y las del motor se piden a la vez para que compartan redibujado.

Preparar una pantalla por primera vez (sombreadores, letras, texturas) cuesta más que un fotograma. Por eso `Overlay` la dibuja plegada durante tres fotogramas y solo entonces empieza a moverla: la penumbra responde a la tecla y el gesto sale entero, sin un tirón al principio. Lo que aparece a mitad del gesto también se dibuja en esos fotogramas, con una opacidad que no se ve: si no, su sombreador se compilaría entonces. La galería carga sus hojas desde la elegida hacia fuera, y cada página de Ajustes se crea antes de que su hoja se abra.

`Pleat` solo tiene efecto mientras se mueve: lisa, su contenido se dibuja directamente; cerrada, no dibuja ni guarda ninguna textura. Su ley de plegado (`bend`, en `shell/shaders/fold.glsl`) está repetida en `Pleat.qml`, que así sabe dónde cae el borde del papel (`reach`) y cuánto hay que desplegarlo para que llegue a un sitio (`fit`). Si cambias una, cambia la otra. Una hoja tiene como mucho 16 caras: es lo que recorre el sombreador.

La orden `plisse` la usan los atajos, así que arranca con lo mínimo: carga solo los módulos del verbo pedido, y el portapapeles y las capturas entran directos a su módulo. El lote de paletas fijas se calcula una vez por versión y se guarda.

El gesto de abrir un sobre sale de un solo valor, `lift`, de 0 a 1: posición, giro, solapa y carta son tramos suyos. Así se puede cambiar de sobre a medio abrir y todo vuelve por donde iba.

## Tecnologías

| Elegida | Por qué | Descartada |
|---|---|---|
| **Quickshell** (QML) | Sombreadores, mallas con perspectiva, capas de Wayland, atajos globales, avisos, PipeWire y bandeja en un solo proceso. Está en los repositorios oficiales. | Rofi, Waybar y similares: no permiten perspectiva ni una misma coreografía. AGS: GTK, sin control fino del dibujo. |
| **Fondo dibujado por la interfaz** | La galería se convierte en el fondo sin corte. | hyprpaper, awww: otro proceso y sin esa continuidad. |
| **Motor de color propio** | Garantiza contraste en ambos modos y tiene carácter propio. | matugen y pywal: dan el aspecto Material o paletas sin contraste garantizado. |
| **NetworkManager y BlueZ, por Quickshell** | Son los que usa casi todo el mundo y avisan de cada cambio sin preguntarles cada poco. NetworkManager no se instala solo: cambiar quién lleva la red es decisión tuya. | nm-applet y blueman: otras ventanas con otro diseño. |
| **power-profiles-daemon** | Avisa de cada cambio por D-Bus, no pide contraseña y TLP y TuneD ofrecen la misma interfaz. Se arranca solo al usarlo. | Escribir en `/sys`: exige permisos de administrador y choca con quien ya lleve la energía. |
| **Selector de archivos propio** | El portal deja elegir quién lo atiende, así que lo ven todas las aplicaciones que preguntan. Cabe en cualquier pantalla y sigue la paleta. | El de GTK: no admite la paleta ni se encoge. El de KDE: exige servicios de Plasma. |
| **cliphist + wl-clipboard** | Fiables, pequeños, con texto e imágenes. | Un historial propio: más código sin ventaja. |
| **plasma-integration + Breeze** | Dolphin lee el esquema de KDE y se repinta en vivo, sin perder funciones. | Kvantum y qt6ct: rompen parte de la integración de KDE. |
| **Configuración en Lua** | Es el formato actual de Hyprland. | `hyprland.conf`: formato anterior. |

## Desarrollo

```bash
tests/check.sh
```

Ejecuta todo; `tests/check.sh engine`, `setup`, `entrance`, `lint` o `hyprland` ejecutan un grupo.

- `PLISSE_SHELL=ruta` usa otra carpeta de interfaz.
- `PLISSE_SYSROOT=ruta` cambia la raíz del sistema para probar la parte de SDDM sin tocar la tuya.
- `PLISSE_SLOW=8` ralentiza las animaciones para revisarlas.
- `PLISSE_DEV=1` recarga la interfaz al guardar un archivo.
- `tools/build-shaders.sh` recompila los sombreadores tras editarlos (necesita `qt6-shadertools`).
- `python3 tools/build-icons.py` regenera los iconos desde los trazos de `shell/design/Glyph.qml`.
