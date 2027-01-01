# gtty-shaders

**Living backdrops and cursor effects for the [Ghostty](https://ghostty.org) terminal.**

![Four backdrops moving behind the same code: a hydrogen atom, three orbiting suns, a Julia set and a Sierpinski zoom](docs/backdrops.webp)

Put a hydrogen atom, a Julia set or three orbiting suns behind your shell, and give the cursor a trail
worth watching. There are nine backdrops and ten cursor effects, all drawn live by your graphics card.
Many of them respond as you work: each key makes the atom emit a photon, and the field around the suns
bends towards your cursor.

Every shader is a single file, made to keep your text readable. They run in Ghostty on Linux and macOS,
and in [cmux](https://github.com/manaflow-ai/cmux).

## Try it

**The fun way:** [ghostfx](https://github.com/etensor/ghostfx) installs them all and lets you switch,
stack and colour them live.

**By hand:**

```bash
git clone https://github.com/etensor/gtty-shaders ~/.config/ghostty/gtty-shaders
```

Pick one, add it to your Ghostty config, and reload:

```ini
custom-shader = ~/.config/ghostty/gtty-shaders/cursor/cursor_phosphor.glsl
```

Add more lines to stack more of them. Put a backdrop first and the cursor effects after it.

## Cursor

![A terminal trying on several cursor effects: phosphor blocks, a woven portal, fine symbols, falling glyphs and a circuit track](docs/hero.gif)

<table>
<tr>
<td width="50%"><img src="docs/cursor_phosphor.gif" alt="cursor_phosphor"><br><b><a href="cursor/cursor_phosphor.glsl"><code>cursor_phosphor</code></a></b><br>An old CRT that remembers where the beam has been.</td>
<td width="50%"><img src="docs/cursor_energy.gif" alt="cursor_energy"><br><b><a href="cursor/cursor_energy.glsl"><code>cursor_energy</code></a></b><br>The cursor stands in a small portal, and travels through it.</td>
</tr>
<tr>
<td width="50%"><img src="docs/cursor_lambda.gif" alt="cursor_lambda"><br><b><a href="cursor/cursor_lambda.glsl"><code>cursor_lambda</code></a></b><br>Jumps leave fine print. At rest, the cursor carries an exponent.</td>
<td width="50%"><img src="docs/cursor_rain.gif" alt="cursor_rain"><br><b><a href="cursor/cursor_rain.glsl"><code>cursor_rain</code></a></b><br>The path breaks into glyphs, and they fall.</td>
</tr>
<tr>
<td width="50%"><img src="docs/cursor_circuit.gif" alt="cursor_circuit"><br><b><a href="cursor/cursor_circuit.glsl"><code>cursor_circuit</code></a></b><br>Jumps are routed like tracks on a circuit board.</td>
<td width="50%"><img src="docs/cursor_lock.gif" alt="cursor_lock"><br><b><a href="cursor/cursor_lock.glsl"><code>cursor_lock</code></a></b><br>Brackets snap shut where the cursor lands.</td>
</tr>
<tr>
<td width="50%"><img src="docs/soliton.gif" alt="soliton"><br><b><a href="cursor/soliton.glsl"><code>soliton</code></a></b><br>Three electrons in orbit around the cursor.</td>
<td width="50%"><img src="docs/flux.gif" alt="flux"><br><b><a href="cursor/flux.glsl"><code>flux</code></a></b><br>A magnetic field that tightens as you type.</td>
</tr>
</table>

### For when you stop typing

These two draw nothing until the cursor has been still for a moment, so they go with any of the others.

<table>
<tr>
<td width="50%"><img src="docs/cursor_idle.gif" alt="cursor_idle"><br><b><a href="cursor/cursor_idle.glsl"><code>cursor_idle</code></a></b><br>The cursor breathes, and two glints travel round it.</td>
<td width="50%"><img src="docs/cursor_aurora.gif" alt="cursor_aurora"><br><b><a href="cursor/cursor_aurora.glsl"><code>cursor_aurora</code></a></b><br>A thin edge of light that drifts through neighbouring colours.</td>
</tr>
</table>

## Any colour

![cursor_phosphor in amber, blue, purple and pink](docs/colours.gif)

`cursor_phosphor`, `cursor_energy`, `cursor_lambda`, `cursor_idle`, `cursor_aurora` and `flux` have one line
to change:

```glsl
#define ACCENT vec3(0.72, 0.45, 1.00) // purple
```

Or let [ghostfx](https://github.com/etensor/ghostfx) do it, and see it straight away:

```bash
ghostfx --set cursor_phosphor@amber cursor_idle@ff8800
```

If you edit the file by hand, remove its line from your config, reload, put it back and reload
again. Ghostty only reads a shader anew when the list changes.

## Backdrop

Nine worlds to work in front of.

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
In the ones with a resting effect, `RESTING` does the same for that part. `cursor_rain`,
`cursor_circuit`, `cursor_lock` and the first four backdrops take their colours from your theme.

Want them to dance? [Afterglow](https://github.com/etensor/afterglow) plays some of them to your music.

## Make one

```bash
tools/render.py cursor/cursor_rain.glsl rain.gif   # preview without opening Ghostty (--close for large type)
tools/check.sh                                     # compile them all
```

Ghostty's y axis points up on Linux and down on macOS, so `render.py --macos` shows what a Mac
would draw. Every push also renders the collection on a real Mac GPU.

Ideas and shaders are welcome in the [issues](https://github.com/etensor/gtty-shaders/issues).

MIT licensed. The symbols in `cursor_lambda` are drawn from
[Latin Modern Math](https://www.gust.org.pl/projects/e-foundry/lm-math), under the GUST Font License.
Made with help from Claude and Codex.
