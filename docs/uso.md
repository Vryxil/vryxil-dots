**Español** · [English](en/usage.md)

# Uso

## Galería de fondos

Al aplicar un fondo, el libro se cierra y el escenario se levanta como un estor: detrás está el fondo que tenías. La hoja elegida se pliega en acordeón y se abre del centro a los bordes hasta convertirse en el nuevo. En los demás monitores cae como una cortina. A la vez se calcula la paleta y se tiñe todo el escritorio.

Ese gesto es la transición *Cortina plisada* de **Ajustes › Fondos**. Con *Velo* o *Ninguna*, la galería se cierra y el fondo se funde o cambia al instante.

- Formatos: JPEG, PNG, WebP, BMP, TIFF y GIF (primer fotograma). AVIF, HEIC y JXL si Pillow los admite en tu sistema.
- `R` o el botón de actualizar vuelven a leer las carpetas. También se hace al abrir la galería.
- El último fondo se recuerda. En **Ajustes › Fondos** puedes pedir uno al azar en cada inicio.

## Pantallas

**Ajustes › Pantalla** muestra tus monitores a escala; arrástralos para colocarlos. Solo ofrece los modos que declara cada monitor y las escalas que Hyprland acepta.

![Pantallas](img/pantallas.jpg)

*Probar cambios* los aplica durante **15 segundos**. Si no confirmas, todo vuelve a como estaba. Quien lo restaura es un proceso aparte: funciona aunque te quedes sin imagen o se cierre la interfaz. `Super` `⇧` `⌫` lo deshace al momento. Hasta que confirmas no se guarda nada.

**Frecuencia variable** (FreeSync, Adaptive-Sync, VRR). *Siempre* la mantiene encendida; *A pantalla completa* la enciende solo cuando una ventana ocupa toda la pantalla. Debajo se lee si está encendida ahora mismo y, si no puede estarlo, el motivo. Lo que elijas se conserva aunque la pantalla no la ofrezca todavía. Si no la ofrece:

1. Actívala en el menú del propio monitor, con sus botones. Suele llamarse *FreeSync* o *Adaptive-Sync*.
2. Usa DisplayPort si el monitor lo tiene. Por HDMI depende de la tarjeta gráfica: AMD la da si el monitor la anuncia; NVIDIA, solo con pantallas HDMI 2.1; Intel, nunca.

**Profundidad de color.** *8 bits* o *10 bits* por color. Con 10 los degradados salen más finos, si la pantalla los tiene: debajo se lee si declara menos o si no los ha aceptado.

**Rango RGB.** Qué valores usa la gráfica para el negro y el blanco. Si no coincide con lo que espera la pantalla, el negro se ve gris o las sombras se empastan.

| Opción | Cuándo |
|---|---|
| *Automático* | Decide la gráfica. Suele acertar |
| *Completo* | De 0 a 255: lo normal en un monitor. Pruébalo si el negro se ve gris |
| *Limitado* | De 16 a 235: lo normal en un televisor. Pruébalo si las sombras se pierden en negro |

Lo ofrecen los controladores de AMD e Intel; el de NVIDIA, no. El núcleo lo olvida al apagar el equipo, así que Plissé lo vuelve a poner al iniciar sesión.

El **brillo** de un monitor externo también está aquí y se aplica al momento: mira [Brillo](#brillo).

`plisse doctor` resume todo esto por pantalla.

## Conectividad

**Ajustes › Conectividad** reúne redes y Bluetooth. También se abre pulsando el icono de red o el de Bluetooth de la barra, o el nombre bajo su arco en el tocador. El botón central sobre esos iconos enciende o apaga la radio.

![Conectividad](img/conectividad.jpg)

**Redes**

- Pulsa una red para conectarte. Si pide contraseña, la fila se despliega para escribirla; si no es correcta, lo dice y puedes corregirla ahí mismo.
- La red en uso enseña dirección, puerta de enlace, DNS, banda y velocidad. Desde ella puedes desconectarte, olvidarla o decidir si se conecta sola.
- **Otra red** es para las que ocultan su nombre. Las guardadas que no están cerca se pueden olvidar en su propia fila.
- El cable aparece arriba, y las VPN que tengas en NetworkManager, debajo. En el tocador, el cable tiene su propio arco: púlsalo para desconectarlo o volver a conectarlo.

**Bluetooth**

- Al abrir la pestaña busca durante 40 segundos, salvo que haya algo conectado: buscar entrecorta el sonido de unos auriculares. **Buscar** lo hace en cualquier momento.
- Pulsa un dispositivo para emparejarlo. Si usa un código, se muestra o se pide en la propia fila.
- **Visible para otros** permite emparejar desde un teléfono durante 3 minutos. Solo se aceptan peticiones con la pestaña abierta, y siempre se pregunta.
- Si lo apagas, **sigue apagado al reiniciar**. El modo avión también lo respeta.
- Encenderlo quita también el bloqueo del sistema y, si el servicio está parado, lo activa. Esto último pide la contraseña de administrador una vez.

El **modo avión** apaga todas las radios. Después puedes encender solo el Bluetooth o el Wi-Fi.

### Si la red la lleva otro programa

Elegir redes desde aquí necesita NetworkManager. Si usas iwd, systemd-networkd, dhcpcd o netctl, tu conexión sigue funcionando, pero la lista no aparece. Cambiar corta la red un momento y hay que volver a escribir la contraseña del Wi-Fi, así que Plissé no lo hace por ti.

Instálalo mientras tengas conexión:

```bash
sudo pacman -S --needed networkmanager
```

Mira cuál está activo:

```bash
systemctl list-unit-files --state=enabled | grep -E 'iwd|networkd|dhcpcd|netctl'
```

Desactiva los que salgan (aquí, iwd y systemd-networkd) y activa NetworkManager:

```bash
sudo systemctl disable --now iwd.service systemd-networkd.service
```

```bash
sudo systemctl enable --now NetworkManager.service
```

Cierra la sesión y vuelve a entrar. Para volver atrás, desactiva NetworkManager y activa los que tenías.

## Portapapeles y privacidad

![Portapapeles](img/portapapeles.jpg)

`Super` `V` abre el historial. Escribe para buscar, `←` `→` filtran por tipo, `Intro` pega, `Supr` olvida un elemento.

- Por defecto el historial vive en memoria y **desaparece al cerrar la sesión**. Puedes guardarlo en disco desde Ajustes.
- Cuando las imágenes suman demasiado (256 MB, o la cuarta parte de la carpeta de la sesión si es menos; 1 GB en disco), se olvidan las más antiguas. Los textos no cuentan.
- No se guarda lo que un gestor de contraseñas marca como secreto, ni lo que se copia desde las aplicaciones excluidas, ni lo que parece una clave privada, un token conocido o un número de tarjeta.
- `Ctrl` `P` activa el modo privado: deja de guardar hasta que lo apagues.
- El botón de la papelera vacía el historial y elimina las miniaturas.
- La ventana del historial sale en negro en capturas y al compartir pantalla.

## Capturas de pantalla

| Teclas | |
|---|---|
| `ImprPant` | Toda la pantalla (con varios monitores, todos) |
| `Super` `ImprPant` | La ventana activa |
| `Super` `⇧` `S`, `Super` `C` o `⇧` `ImprPant` | Una zona: arrastra para dibujarla, o haz clic para tomar la ventana o el monitor que haya debajo. `Esc` cancela |

![Captura de pantalla](img/captura.jpg)

Se guardan en `~/Imágenes/Capturas` y se copian al portapapeles. Al terminar aparece en la esquina una copia en papel: un clic la abre, el icono de carpeta la muestra en tu gestor de archivos y el clic derecho la retira. Si algo falla, ahí mismo se dice qué ha pasado.

También desde la terminal: `plisse capture screen`, `window` o `area`.

## Sonido y micrófono

El Tocador (`Super` `A`) tiene un control plisado para el sonido y otro para el micrófono. El botón de su izquierda silencia.

- En el teclado, las teclas de volumen mueven el sonido, y con `⇧` el micrófono.
- En la barra, la rueda o dos dedos sobre los iconos cambian el sonido; sobre el icono del micrófono, el micrófono.
- A cero se muestran igual que silenciados. El botón recupera el último nivel que se oía.
- Mover el nivel de un micrófono silenciado no lo activa: eso solo lo hacen su botón y sus teclas de silencio.
- El control y el icono aparecen solo si hay un micrófono conectado.

![Sonido](img/sonido.jpg)

**Ajustes › Sonido** guarda lo demás:

- **Salida**: por dónde suena, el nivel y el equilibrio entre izquierda y derecha. Pulsa la **I** o la **D** para oír solo ese altavoz. El equilibrio se conserva al subir o bajar el volumen.
- **Micrófono**: con qué te oyen, un medidor en vivo y **Grabar y oírme**, que graba cuatro segundos, te los devuelve y borra la grabación.
- **Aplicaciones**: el volumen de cada una, y a qué salida va. *Automática* sigue a la salida en uso.
- **Avisos**: cómo suenan las notificaciones, cuánto y por qué aplicaciones. Lo cuenta [Notificaciones](#notificaciones).
- Despliega un dispositivo para cambiar su conector (altavoces, auriculares, línea) o el modo de la tarjeta (HDMI, analógico, manos libres…), si los tiene.

## Notificaciones

`Super` `N`, o la carta que cuelga junto al reloj. Cada aplicación es un sobre. El elegido se pone delante, se abre y deja salir su carta, con un aviso en cada pliego; el que estás leyendo queda extendido.

![Notificaciones](img/notificaciones.jpg)

| Teclas | |
|---|---|
| `←` `→` | Cambiar de sobre |
| `↑` `↓` | Cambiar de aviso |
| `Intro` | Abrir lo que propone el aviso; si no propone nada, su aplicación |
| `1` a `9` | Pulsar uno de sus botones |
| `Supr` | Descartar el aviso. También puedes pulsar la tecla dibujada abajo |
| `⇧` `Supr` | Descartar todos los de esa aplicación |
| `D` | No molestar |

Al abrir un aviso o pulsar uno de sus botones, el menú se cierra para dejarte ver la aplicación.

Con el ratón: un clic en un sobre lo abre y otro en un pliego lo extiende; el botón derecho descarta. La rueda recorre los avisos, y dos dedos de lado, los sobres. La papelera de arriba lo vacía todo.

**Sin leer.** Mientras quede algo por leer, junto al reloj cuelga una carta con el número. Con el cursor encima dice de quién es. Los sobres sin leer son de color y llevan lacre. Un aviso queda leído al abrir su sobre, al pulsarlo cuando aparece en pantalla o al cerrar el menú.

**No molestar** calla los avisos en pantalla, salvo los urgentes, y los guarda aquí. Se activa con `D`, con la campana de arriba, con el botón central sobre la carta de la barra o en el tocador.

**En espera.** Con algo a pantalla completa (un vídeo, un juego, `Super` `F`) o con la sesión bloqueada no sale ni suena ningún aviso, tampoco los urgentes. Al salir o al desbloquear se te cuenta una vez, y suena una sola vez. Si era uno, sale tal cual; si eran varios, un papel se despliega con cuántos son y de quién. Los urgentes salen aparte, enteros. Pulsa el resumen para abrir este menú, o con el botón derecho para retirarlo: seguirán sin leer.

- Con varias pantallas cuenta la que estás usando, que es donde saldrían.
- `Super` `M` amplía sin tapar la barra, así que ahí los avisos salen como siempre.
- Cambiar a otro escritorio también es salir. Si vuelves a la pantalla completa con el resumen todavía a la vista, espera otra vez.

![Ajustes de los avisos](img/avisos.jpg)

**Cómo suenan.** Plissé tiene sus propios sonidos, de cristal y papel: uno para un aviso, otro que se abre como un abanico al volver de la pantalla completa o del bloqueo, uno para lo urgente y un toque para los detalles. Varios avisos seguidos suenan una vez. En **Ajustes › Sonido › Avisos** se oyen, se ajusta el volumen o se apagan.

Ahí también se decide por qué aplicaciones suena Plissé. Cada una aparece la primera vez que te avisa y se queda en la lista, aunque el aviso ya no esté:

- **Automático**: suena Plissé, salvo que la aplicación pida silencio o ya haga su propio ruido. Eso lo aprende solo: la primera vez puedes oír los dos.
- **Siempre**: suena Plissé pase lo que pase. Es lo suyo para Discord y otras que tienen su sonido: apágalo en sus ajustes y elige esto.
- **Nunca**: no suena por ella.

Telegram deja que suene Plissé sin tocar nada; si le has puesto un tono a un chat, se oye ese tono. Y con **También en los programas**, los que piden sus sonidos al escritorio, como Dolphin, usan los mismos.

Se guardan los 40 últimos y se olvidan al cerrar la sesión.

## Rendimiento

`Super` `P`, o el botón del arco en el tocador. Cada recurso es un nicho de papel con diez arcos, uno dentro de otro. Se levantan y se tiñen de dentro afuera: **cada arco es un 10 %**. En reposo solo queda la puerta del fondo. Todos los nichos miran al que está elegido, y la ficha de abajo cuenta sus detalles.

![Rendimiento](img/rendimiento.jpg)

- `←` `→` cambian de nicho; `1` a `5` van directas; `Esc` cierra. También puedes pulsarlos.
- La ficha enseña el uso de cada hilo, la temperatura y las aplicaciones que más trabajan o más memoria ocupan, sumando todos sus procesos; la memoria de vídeo; el espacio de cada disco y quién lo usa, y lo que baja y sube.
- El disco se usa a ráfagas, así que su lista suma lo que ha leído y escrito cada aplicación **desde que abriste el menú**. Si ves actividad y no sabes de quién es, elige Disco y déjalo abierto un minuto. «El sistema» es todo lo que no es una aplicación tuya: servicios, registros y el propio sistema de archivos.
- En disco y red un arco no es un 10 %: usan una escala que comprime lo grande, porque si no un vídeo no se vería al lado de una copia de archivos. La cifra sí es exacta.
- Solo mide mientras está a la vista. Cerrado no gasta nada, y por eso no guarda historia.

## Energía

`Super` `K`, o el botón del molinillo en el tocador. Un molinillo de papel enseña el perfil puesto: en **Ahorro** es un capullo, en **Equilibrado** se abre a medias y en **Rendimiento** se despliega entero y gira. El cambio se aplica al elegirlo.

![Energía](img/energia.jpg)

- `↑` `↓` cambian de perfil; `1` a `3` van directas; `Espacio` pasa al siguiente; `Esc` o `Intro` cierran. También puedes pulsar un perfil, pulsar el molinillo o usar la rueda sobre él.
- En un portátil dice cuánta batería queda, en tiempo, y lo que está gastando.
- Si el equipo frena por calor, o por estar sobre las piernas, lo dice. Si una aplicación pidió un perfil, dice cuál; al elegir otro, deja de mantenerlo.
- El perfil se conserva al apagar.

Los perfiles los pone `power-profiles-daemon`; el instalador lo ofrece como opcional. Si lo añades después:

```bash
sudo pacman -S --needed power-profiles-daemon
```

No hace falta activar nada ni reiniciar: abre el menú y ya está.

**Si usas TLP, TuneD, auto-cpufreq o system76-power**, ese programa sigue al mando: `power-profiles-daemon` lo detendría al arrancar, así que Plissé ni lo ofrece ni lo despierta mientras haya otro en marcha. Con el paquete `tlp-pd` (TLP) o `tuned-ppd` (TuneD), el menú maneja esos perfiles.

## Touchpad

**Ajustes › Atajos y touchpad › Touchpad** decide cómo te desplazas:

- **Dos dedos**, como siempre, o **el borde**: un solo dedo arriba y abajo por el lado derecho, y de lado a lado por el inferior.
- **Desplazamiento natural**: el contenido sigue a los dedos, como en un teléfono. Apagado, va al revés, como la rueda de un ratón. Vale para las dos formas.

El cambio se nota al momento y se conserva. Es una forma o la otra: con el borde, dos dedos dejan de desplazar. Si `user.lua` fija alguna de las dos cosas, manda, y la página lo dice.

En las listas y en Ajustes la hoja va pegada a los dedos y sigue con inercia al soltarla. También se puede arrastrar la barra lateral, o pulsar en su carril para saltar. Con las animaciones en *Serenas* la inercia es más corta y con *Ninguna* desaparece.

## Reproductor

![Reproductor](img/reproductor.jpg)

`Super` `R`, o un clic en la música de la barra. Maneja lo que **ya esté sonando** en cualquier aplicación que se anuncie al sistema (MPRIS): Spotify, Firefox, Chromium, VLC, Elisa… mpv necesita el paquete `mpv-mpris`.

| Teclas | |
|---|---|
| `Espacio` | Pausar o seguir |
| `←` `→` | Atrás o adelante 5 segundos |
| `⇧` `←` `→` | Canción anterior o siguiente |
| `↑` `↓` · `M` | Volumen · silencio |
| `S` · `R` | Aleatorio · repetir |
| `Re Pág` `Av Pág` | Otra fuente |
| `1` … `9` · `0` | Una fuente concreta · automática |

**Elegir la fuente.** Cuando hay varias aplicaciones con música, aparecen plegadas bajo la portada con su icono. Pulsa una y el reproductor, la barra y las teclas multimedia trabajan solo con ella, aunque otra empiece a sonar después. *Lo que suene* vuelve a seguir a la última. Debajo se lee por qué salida suena; púlsalo para cambiarla.

El borde plisado mide la canción: pulsa o arrastra sobre él para moverte. Las teclas multimedia funcionan siempre, también con el reproductor cerrado. En la barra, el clic central pausa y la rueda cambia el volumen; se oculta en **Ajustes › Apariencia**.

## Pantalla de entrada (SDDM)

Lleva tu fondo, tu paleta y tu modo claro u oscuro, y se actualiza sola cada vez que los cambias. Si varias personas usan el equipo, cada una ve los suyos.

- `Intro` entra, `Alt` `←` `→` cambia de persona y `F2` cambia de sesión.
- Apagar y reiniciar piden una segunda pulsación.
- Tu retrato sale de `~/.face`, si existe. Después de cambiarlo: `plisse theme apply`.
- Se instala con el resto. Para añadirla más tarde o usarla en lugar de otra, repite el instalador con `--sddm`.

Para verla sin cerrar la sesión:

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/plisse
```

## Color

- **Del fondo**: la paleta sale de los colores de la imagen. **Paleta fija**: una de las seis de la casa.
- **Oscuro**, **Claro** o **Según el fondo** (claro si la imagen es luminosa). Firefox y los demás navegadores lo siguen al momento si su tema está en *Automático*, que es lo normal.
- **Acento**: automático, uno de los colores del fondo o el tuyo en hexadecimal. Si no contrasta, se ajusta su luminosidad.

## Iconos

**Ajustes › Apariencia › Iconos** muestra los temas instalados, cada uno con sus propios iconos. Al elegir uno cambia al momento en Dolphin y las demás aplicaciones Qt, en el lanzador, en los avisos y en las aplicaciones GTK.

![Selector de iconos](img/iconos.jpg)

- Si el tema tiene variante clara y oscura (Papirus, Tela, Colloid…), aparece una sola vez y la variante sigue al modo.
- **Conservar las carpetas de Plissé** mantiene las carpetas plisadas, teñidas con tu acento, y toma lo demás del tema elegido. En GTK las carpetas son siempre las del tema.
- Para añadir más, instálalos con pacman o desde el AUR, o copia su carpeta en `~/.local/share/icons`, y pulsa *Buscar*. Por ejemplo:

```bash
sudo pacman -S papirus-icon-theme
```

- Si desinstalas el que estabas usando, se vuelve a los de Plissé en el siguiente cambio de tema, y `plisse doctor` lo avisa.

## Aplicaciones predeterminadas

**Ajustes › Aplicaciones** decide qué programa abre cada cosa: navegador, correo, archivos, terminal, texto, imágenes, vídeo, música, PDF y comprimidos. Pulsa una fila para desplegarla y elige. Con el teclado: `Tab`, `Intro` y `Esc` para plegar.

![Aplicaciones predeterminadas](img/aplicaciones.jpg)

- La elección se guarda en `~/.config/mimeapps.list`, el archivo que leen Dolphin, los navegadores, `xdg-open` y las aplicaciones GTK. Si la cambias desde otro programa, aquí se ve.
- **Archivos** decide también `Super` `E`; **Terminal**, `Super` `Intro`, los programas de consola del lanzador y «Abrir terminal» en Dolphin.
- Solo se ofrecen programas instalados que declaran saber abrir ese tipo. Si el elegido no abre todos los formatos, la fila dice cuáles abre otro.
- Si `user.lua` fija `plisse.terminal` o `plisse.files`, manda sobre los atajos, y la fila lo indica.
- Un programa que ya estaba abierto puede necesitar reiniciarse. Dolphin, por ejemplo, para usar la terminal nueva.

También desde la terminal:

```bash
plisse apps set browser firefox
```

## Selector de archivos

Cuando una aplicación pide abrir, guardar o elegir una carpeta, la ventana es de Plissé: con los colores del fondo y siempre dentro de la pantalla. En una pequeña esconde primero la vista previa y deja los sitios en iconos.

![Selector de archivos](img/archivos.jpg)

| Teclas | |
|---|---|
| Escribir | Busca aquí y en las subcarpetas. Si empieza por `/` o `~`, es una ruta, y `Tab` la completa |
| `↑` `↓` · `Intro` | Moverse · abrir la carpeta o elegir el archivo |
| `Retroceso` · `Alt` `←` `→` | Subir una carpeta · atrás y adelante |
| `Espacio` · `⇧` + flechas · `Ctrl` `A` | Marcar varios, si la aplicación lo admite |
| `Ctrl` `1` · `2` | Lista · láminas |
| `Ctrl` `N` · `Ctrl` `H` | Carpeta nueva · enseñar los ocultos |
| `Ctrl` `L` | Escribir la ruta |
| `Ctrl` `Intro` | Elegir la carpeta en la que estás |

- Un clic fuera no cancela: la ventana se recoge en una pestaña abajo, para mirar lo que hay detrás. Púlsala para seguir. `Esc` cancela.
- A la izquierda están tus carpetas, lo que tengas fijado en Dolphin y las unidades conectadas.
- Si vas a reemplazar un archivo, pregunta antes.
- Recuerda la vista, el orden y la última carpeta.
- Las miniaturas son las mismas que usa Dolphin.

Para volver a la ventana de GTK, apaga **Ajustes › Aplicaciones › Elegir archivos con Plissé**.

**Firefox** usa la suya hasta que se le dice lo contrario: abre `about:config`, busca `widget.use-xdg-desktop-portal.file-picker` y pon un `1`.

## Brillo

Las teclas cambian el brillo de **la pantalla que estás usando**, sea la del portátil o un monitor externo. En el tocador hay un deslizador por pantalla, y en **Ajustes › Pantalla**, el de la elegida.

El mínimo es el **1 %**, que se muestra como «1»: tenue, pero nunca apagado. Al cabo de 4 minutos sin actividad la pantalla del portátil se atenúa, y recupera su brillo en cuanto vuelves.

**Monitores externos.** Plissé les habla por el propio cable de vídeo (DDC/CI). Si no aparece su deslizador, Ajustes dice por qué. Lo habitual:

1. Activa **DDC/CI** en el menú del propio monitor, con sus botones. Algunos lo bloquean también con un modo de imagen, como sRGB, HDR o ahorro de energía.
2. Conéctalo directamente. Hay adaptadores y bases que no dejan pasar esas órdenes.

Si ya tenías abierto el tocador cuando lo activaste, ciérralo y vuelve a abrirlo. Desde un monitor que no responde, las teclas manejan la pantalla del portátil.

## Movimiento

*Completas*, *Serenas* (fundidos cortos, sin perspectiva ni parallax) o *Ninguna*.

Los escritorios llegan desde donde están: al ir a un número mayor el nuevo entra por la derecha, y a uno menor, por la izquierda.

## La orden `plisse`

| Orden | |
|---|---|
| `plisse wallpaper set RUTA` · `next` · `prev` · `random` | Cambia el fondo |
| `plisse theme dark` · `light` · `auto` · `toggle` | Modo |
| `plisse theme preset NOMBRE` · `wallpaper` | Origen del color |
| `plisse icons list` · `set NOMBRE` | Temas de iconos |
| `plisse apps list` · `set PAPEL NOMBRE` | Aplicaciones predeterminadas |
| `plisse apps run -- PROGRAMA` | Abre un programa en la terminal elegida |
| `plisse link bluetooth on` · `off` | Bluetooth; al encenderlo quita el bloqueo |
| `plisse link airplane on` · `off` | Modo avión |
| `plisse link hidden NOMBRE` | Conecta con una red oculta; pide la contraseña |
| `plisse open settings bluetooth` · `touchpad` | Abre directamente esa pestaña |
| `plisse touchpad scroll fingers` · `scroll edge` | Desplazarse con dos dedos o por el borde |
| `plisse touchpad natural on` · `off` | Desplazamiento natural |
| `plisse link status` | Estado de red y radios |
| `plisse sound status` · `mode` · `port` · `move` | Tarjetas, conectores y salida de cada aplicación |
| `plisse sound test left` · `right` · `both` | Prueba los altavoces |
| `plisse perf` | Uso del equipo, en texto |
| `plisse energy` · `saver` · `balanced` · `performance` · `next` | Muestra o cambia el perfil de energía |
| `plisse brightness up` · `down` | Brillo; sin pantalla integrada, el del monitor en uso |
| `plisse ddc list` | Qué monitores externos responden y con qué brillo |
| `plisse library [--force]` | Actualiza la biblioteca |
| `plisse open gallery` · `clipboard` · `player` · `launcher` · `control` · `notifications` · `performance` · `energy` · `session` · `settings [sección]` | Abre una pantalla |
| `plisse media toggle` · `next` · `previous` · `stop` · `status` | Lo que esté sonando |
| `plisse media sources` · `source NOMBRE` · `source auto` | Fuentes del reproductor |
| `plisse clip wipe` · `pause on` · `pause off` | Portapapeles |
| `plisse display confirm` · `revert` | Prueba de pantalla en curso |
| `plisse config [clave] [valor]` | Lee o cambia un ajuste |
| `plisse shell restart` | Reinicia la interfaz |
| `plisse doctor` | Revisa la instalación |
