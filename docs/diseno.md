**Español** · [English](en/design.md)

# Diseño

## La idea

Una sola materia: papel mate y tela plisada bajo una luz rasante. Y una sola regla: **lo activo se despliega; lo demás permanece plegado.** Casi todo sale de ahí. La galería es un libro acordeón con una hoja abierta. Los ajustes son lomos; el elegido se abre. En el portapapeles, el elemento seleccionado se extiende y los demás son un doblez. Un interruptor es una puerta y un control de volumen, una fila de pliegues. En el reproductor, un abanico rodea la portada y se tiñe pliegue a pliegue: es la barra de tiempo. En pausa se recoge. En Rendimiento la materia es la propia marca: arcos anidados que se levantan según lo que trabaja el equipo. En Energía es un molinillo: cuanto más se le pide al equipo, más se despliega. El selector de archivos es un cuaderno: entrar en una carpeta pasa la hoja hacia un lado, y salir, hacia el otro. La pantalla de entrada es una puerta en medio de tu fondo: se entreabre al comprobar la contraseña y vuelve a su marco si no coincide.

## La forma

- **El arco.** La marca son arcos anidados. Reaparece en los nichos de Rendimiento, los interruptores, el día de hoy en el calendario, las puertas de la sesión, la portada del reproductor, la entrada y el bloqueo.
- **El pétalo.** Cada hoja tiene tres esquinas discretas y una, abajo a la derecha, muy redondeada. Crece cuando el elemento está elegido: la selección se nota en la forma, no solo en el color.
- **El pliegue.** Bandas alternas de luz y sombra. Está en las carpetas de Dolphin, en los lomos y en las transiciones.

Las superficies son opacas. La profundidad viene de la sombra, el canto y la perspectiva, no de la transparencia ni del desenfoque.

## La letra

| | |
|---|---|
| **Newsreader** | Títulos, números y nombres. La cursiva marca lo elegido. |
| **Hanken Grotesk** | Interfaz y Dolphin |
| **DM Mono** | Terminal |

## El movimiento

Seis curvas para todo (`shell/core/Motion.qml`):

| Curva | Cuándo |
|---|---|
| `unfold` | Llegar: rápido y muy asentado |
| `fold` | Irse: coge impulso |
| `glide` | Ir de un sitio a otro |
| `swing` | Pasarse un poco y volver |
| `steady` | Desplegar una hoja: el tiempo va parejo, porque cada pliegue ya frena al estirarse |
| `gather` | Recogerla: el último pliegue cede nada más pedirlo |

Un pliegue que no se ve no cuenta. Al abrir, las caras se estiran una tras otra durante todo el gesto; al cerrar, se recogen en orden inverso hasta el borde. Las ventanas de las aplicaciones hacen lo mismo en Hyprland (`config/hypr/plisse/motion.lua`): se abren desde una línea y se pliegan hasta ella antes de desvanecerse. Cambiar de escritorio es pasar la página: uno empuja al otro de lado a lado de la pantalla, con un lomo en medio.

Las caras son una cadena de bisagras. Cada una arranca un poco después que la anterior y sin tirón, como si la que ya se mueve se la llevara por el doblez. Cerrada del todo, una hoja no ocupa nada: sale de una línea y vuelve a ella por el mismo camino. Lo que hay detrás se apoya en su borde: al desplegarse una fila, las de debajo bajan lo que baja el papel, y al cambiar de sección lo que suelta una hoja lo toma la siguiente. El color de lo elegido no espera: contesta enseguida, y el papel se toma lo suyo.

La luz entra siempre rasante desde arriba a la izquierda, también en una hoja que se abre desde la derecha. Lo que cambia es hacia dónde mira cada cara: la que se vuelve hacia la luz se aclara, la que le da la espalda se apaga, y una cara muy levantada deja su sombra en la de al lado hasta que se tumba. Al quedar lisa no debe notarse que estuvo doblada. La cámara está lejos y a la altura de la bisagra: se ve el doblez, no la perspectiva.

Los pliegues son geometría real: un sombreador de vértices dobla una malla y otro calcula la luz de cada cara según su ángulo (`shell/shaders`). Para una pieza nueva bastan `Pleat`, que dobla lo que lleve dentro, y `Crease`, que le da el gesto. Las animaciones ocurren solo como respuesta a algo. En reposo la interfaz no dibuja: 0 % de CPU medido durante 15 segundos.

## El sonido

Un solo instrumento, a medio camino entre una copa de cristal y un arpa, con un roce de abanico casi inaudible delante. Está en mi mayor con séptima y novena, sube siempre y se apaga solo. No hay grabaciones: se compone en `tools/build-sounds.py`.

| Sonido | Cuándo |
|---|---|
| Aviso | Dos notas que suben y un destello |
| Regreso | Cinco varillas que se abren: lo que ha esperado |
| Urgente | La misma llamada dos veces, la segunda más arriba |
| Toque | Una gota: los detalles |

## El color

La paleta se calcula en OKLCH, donde la luminosidad es perceptual.

1. Se reduce la imagen y se agrupan sus píxeles por tono, ponderando superficie, croma y luz.
2. De ahí sale una semilla: el matiz de los neutros y varios acentos.
3. Claro y oscuro se construyen **por separado** desde la semilla, con sus propias escalas de luz y croma. No es una inversión: en oscuro la profundidad sube con la luz; en claro, con la sombra.
4. Los tonos estridentes se amortiguan para que un fondo chillón no convierta el escritorio en un neón.
5. Cada pareja de texto y fondo tiene un contraste mínimo garantizado (4,5:1 en el texto normal). Si no llega, se mueve la luminosidad hasta que llega. Las pruebas lo verifican con cientos de semillas al azar.

Un fondo sin color recibe los neutros de la casa, con un rosa muy apagado.
