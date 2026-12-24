[Español](../diseno.md) · **English**

# Design

## The idea

A single material: matte paper and pleated fabric under grazing light. And a single rule: **what is active unfolds; everything else stays folded.** Almost everything follows from that. The gallery is an accordion book with one leaf open. The settings are book spines; the chosen one opens. In the clipboard, the selected item extends and the others are a crease. A switch is a door and a volume control, a row of folds. In the player, a fan surrounds the cover and takes color fold by fold: it is the time bar. On pause it gathers up. In Performance the material is the mark itself: nested arches that rise according to how hard the machine works. In Energy it is a pinwheel: the more is asked of the machine, the more it unfolds. The file chooser is a notebook: entering a folder turns the page one way, and leaving it, the other. The login screen is a door in the middle of your wallpaper: it opens ajar while the password is checked and returns to its frame if it does not match.

## The shape

- **The arch.** The mark is nested arches. It reappears in the Performance niches, the switches, today's date in the calendar, the session doors, the player cover, the login and the lock screen.
- **The petal.** Each leaf has three discreet corners and one, bottom right, very rounded. It grows when the element is chosen: selection shows in the shape, not only in the color.
- **The fold.** Alternating bands of light and shadow. It is in Dolphin's folders, on the spines and in the transitions.

Surfaces are opaque. Depth comes from shadow, edge and perspective, not from transparency or blur.

## The type

| | |
|---|---|
| **Newsreader** | Titles, numbers and names. Italic marks what is chosen. |
| **Hanken Grotesk** | Interface and Dolphin |
| **DM Mono** | Terminal |

## The motion

Six curves for everything (`shell/core/Motion.qml`):

| Curve | When |
|---|---|
| `unfold` | Arriving: fast and well settled |
| `fold` | Leaving: gathers momentum |
| `glide` | Going from one place to another |
| `swing` | Overshooting a little and coming back |
| `steady` | Unfolding a sheet: time runs evenly, because each fold already slows down as it stretches |
| `gather` | Folding it up: the last fold gives way as soon as it is asked to |

A fold nobody sees does not count. When opening, the faces stretch one after another throughout the gesture; when closing, they gather in reverse order back to the edge. Application windows do the same in Hyprland (`config/hypr/plisse/motion.lua`): they open from a line and fold back into it before fading out. Switching workspaces turns the page: one pushes the other across the screen, with a spine in between.

The faces are a chain of hinges. Each one starts a little after the previous one and without a jerk, as if the one already moving pulled it along by the crease. Fully closed, a sheet takes up no room: it comes out of a line and goes back into it the same way. Whatever is behind rests on its edge: when a row unfolds, the ones below go down as far as the paper does, and when you change section, what one sheet lets go the next one takes. The color of what is chosen does not wait: it answers at once, and the paper takes its time.

The light always comes in at a grazing angle from the top left, even on a sheet that opens from the right. What changes is where each face looks: the one turning towards the light brightens, the one turning its back on it dims, and a face standing upright leaves its shadow on the next one until it lies down. Once flat, nothing should tell it was ever folded. The camera is far away and level with the hinge: you see the crease, not the perspective.

The folds are real geometry: a vertex shader bends a mesh and another computes the light of each face from its angle (`shell/shaders`). A new piece only needs `Pleat`, which folds whatever is inside it, and `Crease`, which gives it the gesture. Animations happen only in response to something. At rest the interface does not draw: 0% CPU measured over 15 seconds.

## The sound

A single instrument, halfway between a glass and a harp, with an almost inaudible brush of a fan in front. It is in E major with seventh and ninth, it always rises and fades by itself. There are no recordings: it is composed in `tools/build-sounds.py`.

| Sound | When |
|---|---|
| Aviso (notification) | Two rising notes and a glint |
| Regreso (return) | Five fan ribs opening: what has been waiting |
| Urgente (urgent) | The same call twice, the second one higher |
| Toque (touch) | A drop: the details |

## The color

The palette is computed in OKLCH, where lightness is perceptual.

1. The image is scaled down and its pixels grouped by hue, weighing area, chroma and light.
2. That yields a seed: the hue of the neutrals and several accents.
3. Light and dark are built **separately** from the seed, with their own lightness and chroma scales. It is not an inversion: in dark, depth rises with light; in light, with shadow.
4. Strident tones are damped so that a loud wallpaper does not turn the desktop into neon.
5. Every text and background pair has a guaranteed minimum contrast (4.5:1 for normal text). If it falls short, lightness is moved until it gets there. The tests verify this with hundreds of random seeds.

A wallpaper without color gets the house neutrals, with a very muted rose.
