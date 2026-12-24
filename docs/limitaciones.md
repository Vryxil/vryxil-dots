**Español** · [English](en/limitations.md)

# Limitaciones

Lo que no se puede hacer hoy, o no del todo, y qué se hace en su lugar.

**Ventanas de otras aplicaciones.** Hyprland aplica un único radio a las cuatro esquinas, así que la esquina de pétalo solo existe en la interfaz de Plissé. Las ventanas usan un radio de la misma familia.

**Kitty no funde los colores.** Al cambiar de tema se repinta en el acto, pero sin transición: Kitty no la ofrece.

**Dolphin.** El color, la letra, los iconos y la selección siguen el tema en vivo. La forma de botones y paneles es la de Breeze; cambiarla exigiría un estilo Qt en C++ compilado para cada versión.

**`kdeglobals` se comparte con Plasma.** Si en el mismo usuario usas también Plasma, verás allí los colores de Plissé. `plisse uninstall` los devuelve.

**GTK.** Las aplicaciones GTK reciben el modo claro u oscuro y el tema de iconos, no la paleta. libadwaita no admite temas externos de forma fiable. Con los iconos de Plissé, GTK conserva los que tuviera, porque no sabe teñir las carpetas con el acento.

**Iconos.** El tema elegido viste las aplicaciones. Los iconos de la propia interfaz (barra, ajustes, botones) son dibujos de Plissé y no cambian. Una aplicación que traiga su icono fuera de cualquier tema lo conserva.

**Redes.** Elegir redes necesita NetworkManager; con iwd, systemd-networkd u otros, la sección lo dice y [los pasos para cambiar](uso.md#si-la-red-la-lleva-otro-programa) son manuales. Las redes de empresa o universidad, que piden usuario o certificado, se añaden con `nm-connection-editor` y después se usan desde aquí. Una VPN debe tener guardada su contraseña. No se puede compartir la conexión ni cambiar la IP o el DNS a mano.

**Bluetooth.** Sin `python-gobject` solo se emparejan los dispositivos que no usan código. No se envían ni reciben archivos. BlueZ apenas explica por qué falla una conexión, así que el aviso es genérico. Si el servicio se activa con la sesión ya abierta, la interfaz se reinicia una vez para verlo. Apagado desde Plissé queda bloqueado en el sistema, que es lo que lo mantiene así al reiniciar: `bluetoothctl power on` no lo enciende; hazlo desde aquí o con `rfkill unblock bluetooth`.

**Touchpad.** El borde y los dos dedos no funcionan a la vez: el controlador solo admite una forma. Hay modelos que no ofrecen el borde. La franja y su ancho los decide el controlador.

**Aplicaciones predeterminadas.** Cada programa puede ignorarlas: algunos preguntan o traen su propia lista. Los colores de Plissé solo visten a Kitty y Dolphin; si eliges otra terminal u otro gestor de archivos, conservan los suyos. Una aplicación GTK que abra un programa de consola usa la terminal que ella conozca, no la elegida.

**Selector de archivos.** Lo ven las aplicaciones que preguntan al sistema: Chromium y los navegadores que derivan de él, las de Electron y las de Flatpak. [Firefox](uso.md#selector-de-archivos) necesita un ajuste. Las que traen su propia ventana la conservan: las de KDE la enseñan con los colores de Plissé, y las de GTK, con los suyos, pero nunca más grande que la pantalla. No borra ni renombra archivos, y solo hace miniaturas de imágenes; las de vídeo aparecen si ya las hizo Dolphin. Si la interfaz no está en marcha, sale la de GTK.

**Portapapeles.** Un texto que copias a mano de una web no lleva ninguna marca de secreto. Si es una contraseña normal, Plissé no puede distinguirla: usa el modo privado. Las exclusiones por aplicación miran la ventana activa en el momento de copiar. `cliphist` no guarda imágenes de más de 5 MB: se pueden pegar, pero no entran en el historial.

**Pegado automático.** Envía `Ctrl` `V`, o `Ctrl` `⇧` `V` en terminales conocidas. Si una aplicación usa otra combinación, el elemento queda copiado y se pega a mano.

**Reproductor.** Maneja lo que suena en otras aplicaciones; no abre archivos ni guarda una biblioteca. Portada, aleatorio, repetir y posición dependen de lo que ofrezca cada aplicación: lo que no ofrece se desactiva. Una emisión en directo no tiene duración, así que el abanico no se puede mover.

**Fuentes del reproductor.** Cada aplicación cuenta como una fuente. Un navegador suele anunciar solo la pestaña que suena, así que no se puede elegir entre dos pestañas.

**Spectacle no funciona en Hyprland.** Pide las capturas a KWin, el compositor de Plasma, y sin él muestra un error. No estorba a las teclas de Plissé; puedes conservarlo si también usas Plasma.

**Teclas de captura de algunos portátiles.** Las hay que no envían `ImprPant` sino `Super` `⇧` `S`, como en Windows: en ellas la tecla captura una zona y no la pantalla entera.

**Micrófonos virtuales.** Quickshell no muestra las fuentes virtuales, como la de EasyEffects. Si la predeterminada es una de ellas, el Tocador, la barra y las teclas manejan el micrófono físico.

**Sonido.** Los modos y conectores son los que declara cada tarjeta, con el nombre que le da su controlador, a menudo en inglés. El equilibrio solo aparece en dispositivos estéreo. Una aplicación puede reclamar su propia salida y no hacer caso de la elegida.

**Notificaciones.** Se agrupan por el nombre que da cada aplicación; las que llegan de un navegador van todas en su sobre, porque es él quien avisa. «Abrir» lleva a la ventana de la aplicación, y solo a la conversación concreta si el aviso lo ofrece. No se puede contestar escribiendo desde el aviso. Las que una aplicación retira por su cuenta desaparecen también de aquí.

**Sonido de los avisos.** Plissé no puede apagar el sonido propio de otra aplicación: eso se hace en sus ajustes. En *Automático* reconoce que una suena sola porque abre y cierra una salida corta con su nombre a la vez que avisa. Si usa una que ya tenía abierta no se nota, y se oyen los dos: elige *Nunca* para ella, o apaga el suyo. Todas las webs de un navegador cuentan como una sola aplicación. Un aviso que sustituye a otro no vuelve a sonar.

**Avisos en espera.** Con el sonido de Plissé el silencio es completo. Si la aplicación pone el suyo, se calla en PipeWire la salida que abre a la vez que avisa, durante unos cinco segundos, y vuelve a su volumen. Lo que ya sonaba no se toca. Por eso, si una aplicación suena antes de avisar puede oírse un instante; si usa una salida que ya tenía abierta, se oye; y una llamada entrante empieza a oírse pasados esos segundos, para que no se te pase. El bloqueo se reconoce cuando lo hace `plisse lock`, que es lo que usan `Super` `L`, el menú de sesión y la inactividad: si lanzas `hyprlock` por tu cuenta, los avisos no esperan.

**Rendimiento.** Lo que se ve depende de lo que publique el equipo. El uso de una gráfica AMD se lee del controlador; el de NVIDIA necesita la biblioteca del paquete `nvidia-utils`; Intel no lo publica, así que se calcula con el tiempo que pasa despierta, y es aproximado. A una gráfica dormida no se le pregunta, porque contestar la despertaría. No guarda historia: mide solo con el menú abierto. El núcleo solo deja ver cuánto disco usan los procesos propios; los de administrador salen juntos como «el sistema». Una aplicación cuenta cuando pide escribir y el disco cuando lo hace, unos segundos después, así que las dos cifras no coinciden al instante. No cierra procesos.

**Energía.** Los perfiles son los que ofrece el equipo a `power-profiles-daemon`: muchos ordenadores de sobremesa y algunos portátiles no tienen Rendimiento, y el menú lo dice. No cambia solo al enchufar o desenchufar, ni permite retocar un perfil; para eso está TLP, que se maneja desde aquí con `tlp-pd`. Desde una sesión remota (SSH) el sistema no deja cambiarlo.

**Modo claro y oscuro en navegadores.** En Hyprland no miran los ajustes de GTK: preguntan a un servicio que da `xdg-desktop-portal-gtk`, y el instalador lo añade. Si en Firefox elegiste un tema a mano, manda ese.

**Pantalla de entrada.** SDDM cierra su ventana en cuanto acepta la contraseña, así que la puerta se entreabre al comprobarla y no llega a abrirse del todo. Con varios monitores, la puerta aparece en el principal y los demás muestran el fondo. El archivo de teclado solo vale si SDDM usa Xorg, que es lo normal en Arch; con `DisplayServer=wayland` hay que indicárselo a su compositor.

**Pantallas.** Las opciones dependen de lo que declare cada monitor. La frecuencia variable, además, depende de la gráfica y del cable: por HDMI, Intel no la da y NVIDIA solo con pantallas HDMI 2.1. Las versiones de Hyprland anteriores a la 0.57 no dicen si una pantalla la admite; en esas, Ajustes lo sabe al elegir «Siempre» y ver que no se enciende. El rango RGB depende del controlador: AMD e Intel lo ofrecen y NVIDIA no. HDR y perfiles de color no se gestionan desde Ajustes; se pueden poner en `user.lua`.

**Brillo de monitores externos.** Lo decide el monitor: tiene que admitir DDC/CI y tenerlo activado en su menú. Cada orden tarda unas centésimas y muchos aplican el cambio a saltos, así que al arrastrar no va tan suave como en un portátil. No se atenúan por inactividad: si uno no contestara al volver, se quedaría a oscuras. Se apagan con los demás a los 8 minutos.

**Monitores con frecuencias distintas.** La interfaz mueve sus animaciones al ritmo del monitor principal. Con uno de 60 Hz y otro de 144 Hz se ven igual de regulares en ambos, pero el rápido no aprovecha todos sus fotogramas. Con un solo monitor, o con varios iguales, van a su frecuencia completa.

**SVG como fondo** no se admite: se omite y se indica.

**Idioma.** La interfaz, el instalador y los mensajes de la orden están solo en español; la documentación está en español e inglés. Dolphin usa el idioma del sistema.
