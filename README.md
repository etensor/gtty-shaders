# gtty-shaders

**Shaders for [Ghostty](https://ghostty.org) that react to your cursor and stay out of the way of your text.**

![A cursor jumping around a terminal. Glyphs fall from its path, a circuit track follows it, and brackets lock on where it lands](docs/stack.gif)

Works in Ghostty on Linux and macOS, and in [cmux](https://github.com/manaflow-ai/cmux).

## Try it

```bash
git clone https://github.com/etensor/gtty-shaders ~/.config/ghostty/gtty-shaders
```

Pick a shader, add it to your Ghostty config, and reload:

```ini
custom-shader = ~/.config/ghostty/gtty-shaders/cursor/cursor_rain.glsl
```

Add more lines to stack more shaders. The animation above is `cursor_rain`, `cursor_circuit`
and `cursor_lock`, in that order.

## Cursor

| | |
|---|---|
| **`cursor_rain`**<br>The path breaks into glyphs, and they fall. | ![](docs/cursor_rain.gif) |
| **`cursor_circuit`**<br>Jumps are routed like tracks on a circuit board. | ![](docs/cursor_circuit.gif) |
| **`cursor_lock`**<br>Brackets snap shut where the cursor lands. | ![](docs/cursor_lock.gif) |
| **`soliton`**<br>Three electrons in orbit around the cursor. | ![](docs/soliton.gif) |
| **`flux`**<br>A magnetic field that tightens as you type. | ![](docs/flux.gif) |

## Backdrop

![Nine backdrops behind the same code](docs/backdrops.jpg)

| Shader | What you are looking at |
|---|---|
| `mandelbrot` | a Julia set that reshapes as you type, with a map of where it lives in the corner |
| `orbitals` | a hydrogen atom changing state; each key emits a photon |
| `sierpinski` | an endless zoom, drawn by testing `u AND v == 0` bit by bit |
| `threebody` | three suns on a figure-eight orbit, with your cursor as a fourth mass |
| `fibonacci` | a golden-angle star field, turning slowly |
| `acid` | slow liquid contours |
| `resonance` | seven waves along the bottom edge |
| `tunnel` | depth lines receding into the margins |
| `halftone` | quiet dots that ripple from the cursor |

`fibonacci`, `acid`, `tunnel` and `halftone` need a dark background. On integrated graphics,
run one backdrop at a time.

## Tune it

Most files start with a few settings. `STRENGTH` is the one to try first: 0 is off, 1 is loud.
The `cursor_*` shaders and the first four backdrops take their colours from your theme.

Two tools of mine use this collection, if you would rather not edit a config:
[ghostfx](https://github.com/etensor/ghostfx) switches and stacks shaders live, and
[Afterglow](https://github.com/etensor/afterglow) plays some of them to your music.

## Make one

```bash
tools/render.py cursor/cursor_rain.glsl rain.gif   # preview without opening Ghostty
tools/check.sh                                     # compile them all
```

Ghostty's y axis points up on Linux and down on macOS, so `render.py --macos` shows what a Mac
would draw. Every push also renders the collection on a real Mac GPU.

Ideas and shaders are welcome in the [issues](https://github.com/etensor/gtty-shaders/issues).

MIT licensed. Made with help from Claude and Codex.
