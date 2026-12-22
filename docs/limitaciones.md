# Limitaciones

Lo que no se puede hacer hoy, o no del todo, y qué se hace en su lugar.

**Ventanas de otras aplicaciones.** Hyprland aplica un único radio a las cuatro esquinas, así que la esquina de pétalo solo existe en la interfaz de Plissé. Las ventanas usan un radio de la misma familia.

**Kitty no funde los colores.** Al cambiar de tema se repinta en el acto, pero sin transición: Kitty no la ofrece.

**Dolphin.** El color, la letra, los iconos y la selección siguen el tema en vivo. La forma de botones y paneles es la de Breeze; cambiarla exigiría un estilo Qt en C++ compilado para cada versión.

**`kdeglobals` se comparte con Plasma.** Si en el mismo usuario usas también Plasma, verás allí los colores de Plissé. `plisse uninstall` los devuelve.

**GTK.** Las aplicaciones GTK reciben el modo claro u oscuro, no la paleta. libadwaita no admite temas externos de forma fiable.

**Portapapeles.** Un texto que copias a mano de una web no lleva ninguna marca de secreto. Si es una contraseña normal, Plissé no puede distinguirla: usa el modo privado. Las exclusiones por aplicación miran la ventana activa en el momento de copiar.

**Pegado automático.** Envía `Ctrl` `V`, o `Ctrl` `⇧` `V` en terminales conocidas. Si una aplicación usa otra combinación, el elemento queda copiado y se pega a mano.

**Pantallas.** Las opciones dependen de lo que declare cada monitor. HDR y perfiles de color no se gestionan desde Ajustes; se pueden poner en `user.lua`.

**SVG como fondo** no se admite: se omite y se indica.

**Idioma.** La interfaz está solo en español. Dolphin usa el idioma del sistema.
