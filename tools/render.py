#!/usr/bin/env python3
"""Render shaders offscreen, without opening Ghostty.

    tools/render.py cursor/cursor_rain.glsl docs/rain.gif
    tools/render.py cursor/cursor_rain.glsl cursor/cursor_lock.glsl stack.gif
    tools/render.py backdrop/orbitals.glsl still.png --at 9

Add --macos to render with Metal's conventions, where y points down.
Shaders run in the order given, as Ghostty runs them. A .gif plays a short session
of typing and jumping; anything else is a single frame. Needs Linux with EGL,
PyOpenGL, numpy, Pillow, and ffmpeg for GIFs.
"""
import argparse, os, struct, subprocess
from pathlib import Path

os.environ.setdefault("PYOPENGL_PLATFORM", "egl")
import numpy as np
from OpenGL.EGL import *
from OpenGL.GL import *
from PIL import Image, ImageDraw, ImageFont

W, H, CW, CH, PAD = 860, 380, 10, 22, 10
FPS = 25
BG, FG, CURSOR = "#0d1017", "#9aa4b2", "#f2b134"
ANSI = ["#1b1f2a", "#e5646e", "#5fbf7f", "#e8b45a", "#5a9bd8", "#a98be0", "#4fc1c0", "#b8c0cc",
        "#4a5163", "#f07a83", "#74d694", "#f3c677", "#77b1e8", "#bfa4f0", "#6cd6d5", "#e6ebf2"]
CODE = ["$ cat orbit.py", "", "def step(bodies, dt):", "    for b in bodies:",
        "        b.v += pull(b, bodies) * dt", "    for b in bodies:", "        b.x += b.v * dt",
        "    return bodies", "", "$ git log --oneline", "a9125fa three cursor effects",
        "67b4afc four backdrops", "", "$ "]
TYPED = "echo wake up"
JUMPS = [(72, 3, .45), (22, 2, 1.05), (64, 12, 1.05), (64, 1, 1.05), (2 + len(TYPED), 13, 1.05)]


def close_up():
    """A small terminal in large type, for effects that stay near the cursor."""
    global W, H, CW, CH, PAD, CODE, TYPED, JUMPS
    W, H, CW, CH, PAD = 760, 392, 20, 44, 20
    CODE = ["$ cat pulse.py", "def pulse(t):", "    return sin(t) ** 2", "", "", "", "$ "]
    TYPED = "echo hello"
    JUMPS = [(29, 1, 1.3), (12, 6, 1.6)]


def rgb(h):
    return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def palette():
    out = [rgb(c) for c in ANSI]
    level = [0, 95, 135, 175, 215, 255]
    out += [[level[r] / 255, level[g] / 255, level[b] / 255] for r in range(6) for g in range(6) for b in range(6)]
    return out + [[(8 + 10 * i) / 255] * 3 for i in range(24)]


def session(rest=0.0):
    """(time, column, row, characters typed) for every cursor move."""
    t, row, moves = 0.0, len(CODE) - 1, [(-9.0, 2, len(CODE) - 1, 0)]
    for i in range(len(TYPED)):
        t += 0.11
        moves.append((t, 3 + i, row, i + 1))
    for col, r, wait in JUMPS:
        t += wait
        moves.append((t, col, r, len(TYPED)))
    return moves, t + 1.1 + rest


class Renderer:
    def __init__(self, shaders, macos=False, hollow=False):
        self.macos, self.hollow = macos, hollow
        d = eglGetDisplay(EGL_DEFAULT_DISPLAY)
        eglInitialize(d, EGLint(), EGLint())
        config, n = (EGLConfig * 1)(), EGLint()
        eglChooseConfig(d, [EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_NONE], config, 1, n)
        eglBindAPI(EGL_OPENGL_API)
        ctx = eglCreateContext(d, config[0], EGL_NO_CONTEXT,
                               [EGL_CONTEXT_MAJOR_VERSION, 4, EGL_CONTEXT_MINOR_VERSION, 3, EGL_NONE])
        surface = eglCreatePbufferSurface(d, config[0], [EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE])
        eglMakeCurrent(d, surface, surface, ctx)
        prelude = (Path(__file__).parent / "prelude.inc").read_text()
        self.programs = [self.program(prelude + Path(s).read_text(), s) for s in shaders]
        glBindVertexArray(glGenVertexArrays(1))
        self.ubo, self.fbo = glGenBuffers(1), glGenFramebuffers(1)
        self.source, *self.targets = [self.texture() for _ in range(3)]
        glEnable(GL_FRAMEBUFFER_SRGB)
        glFrontFace(GL_CW if macos else GL_CCW)
        glPixelStorei(GL_UNPACK_ALIGNMENT, 1)
        glPixelStorei(GL_PACK_ALIGNMENT, 1)
        self.palette, self.screens = palette(), {}
        font = subprocess.run(["fc-match", "-f", "%{file}", "monospace"], capture_output=True, text=True).stdout
        self.font = ImageFont.truetype(font, CH * 16 // 22)

    def program(self, fragment, name):
        p = glCreateProgram()
        # The same triangle, wound the same way, as Ghostty's full_screen.v.glsl.
        vertex = ("#version 430 core\nvoid main() { gl_Position = vec4(gl_VertexID == 2 ? 3.0 : -1.0,"
                  "gl_VertexID == 0 ? -3.0 : 1.0, 1.0, 1.0); }")
        for kind, src in ((GL_VERTEX_SHADER, vertex), (GL_FRAGMENT_SHADER, fragment)):
            s = glCreateShader(kind)
            glShaderSource(s, src)
            glCompileShader(s)
            if not glGetShaderiv(s, GL_COMPILE_STATUS):
                raise SystemExit(f"{name}: {glGetShaderInfoLog(s).decode()}")
            glAttachShader(p, s)
        glLinkProgram(p)
        return p

    def texture(self):
        t = glGenTextures(1)
        glBindTexture(GL_TEXTURE_2D, t)
        glTexImage2D(GL_TEXTURE_2D, 0, GL_SRGB8_ALPHA8, W, H, 0, GL_RGBA, GL_UNSIGNED_BYTE, None)
        for k in (GL_TEXTURE_MIN_FILTER, GL_TEXTURE_MAG_FILTER):
            glTexParameteri(GL_TEXTURE_2D, k, GL_LINEAR)
        for k in (GL_TEXTURE_WRAP_S, GL_TEXTURE_WRAP_T):
            glTexParameteri(GL_TEXTURE_2D, k, GL_CLAMP_TO_EDGE)
        return t

    def screen(self, col, row, typed):
        if (col, row, typed) not in self.screens:
            im = Image.new("RGBA", (W, H), BG)
            g = ImageDraw.Draw(im)
            for r, line in enumerate(CODE):
                line += TYPED[:typed] if r == len(CODE) - 1 else ""
                for c, ch in enumerate(line):
                    color = ANSI[10] if ch == "$" else FG
                    g.text((PAD + c * CW, PAD + r * CH + CH // 22), ch, fill=color, font=self.font)
            x, y = PAD + col * CW, PAD + row * CH
            g.rectangle((x, y, x + CW - 1, y + CH - 1), **({"outline": CURSOR, "width": CH // 22} if self.hollow else {"fill": CURSOR}))
            self.screens[col, row, typed] = np.asarray(im)[::1 if self.macos else -1].copy()
        return self.screens[col, row, typed]

    def frame(self, now, moves):
        i = max(k for k, m in enumerate(moves) if m[0] <= now)
        cur, old = moves[i], moves[max(i - 1, 0)]
        # Ghostty reports the cursor's +y edge: its top on Linux, its bottom on macOS.
        edge = (lambda row: PAD + (row + 1) * CH) if self.macos else (lambda row: H - PAD - row * CH)
        rect = lambda m: (PAD + m[1] * CW, edge(m[2]), CW, CH)
        # Offsets are the std140 layout of the block in prelude.inc.
        # The clock starts well after zero, as it does in a real terminal.
        u, start = bytearray(4496), 40.0
        struct.pack_into("4f", u, 0, W, H, 1, start + now)
        struct.pack_into("4f", u, 208, *rect(cur))
        struct.pack_into("4f", u, 224, *rect(old))
        struct.pack_into("4f", u, 240, *rgb(CURSOR), 1)
        struct.pack_into("4f", u, 256, *rgb(CURSOR), 1)
        struct.pack_into("if", u, 280, 1, start + cur[0])
        struct.pack_into("i", u, 292, 1)
        for k, c in enumerate(self.palette):
            struct.pack_into("3f", u, 304 + 16 * k, *c)
        for at, c in ((4400, BG), (4416, FG), (4432, CURSOR), (4448, BG)):
            struct.pack_into("3f", u, at, *rgb(c))
        glBindBuffer(GL_UNIFORM_BUFFER, self.ubo)
        glBufferData(GL_UNIFORM_BUFFER, len(u), bytes(u), GL_DYNAMIC_DRAW)
        glBindBufferBase(GL_UNIFORM_BUFFER, 1, self.ubo)
        glActiveTexture(GL_TEXTURE0)
        glBindTexture(GL_TEXTURE_2D, self.source)
        glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, W, H, GL_RGBA, GL_UNSIGNED_BYTE, self.screen(*cur[1:]))
        glBindFramebuffer(GL_FRAMEBUFFER, self.fbo)
        glViewport(0, 0, W, H)
        texture = self.source
        for k, p in enumerate(self.programs):
            target = self.targets[k % 2]
            glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, target, 0)
            glBindTexture(GL_TEXTURE_2D, texture)
            glUseProgram(p)
            glDrawArrays(GL_TRIANGLES, 0, 3)
            texture = target
        data = glReadPixels(0, 0, W, H, GL_RGB, GL_UNSIGNED_BYTE)
        return np.frombuffer(data, np.uint8).reshape(H, W, 3)[::1 if self.macos else -1]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("shaders", nargs="+")
    ap.add_argument("out")
    ap.add_argument("--at", type=float, default=2.0, help="time of a still, in seconds")
    ap.add_argument("--rest", type=float, default=0.0, help="leave the cursor alone this long at the end")
    ap.add_argument("--hollow", action="store_true", help="outline the cursor instead of filling it")
    ap.add_argument("--macos", action="store_true", help="render the way Metal does")
    ap.add_argument("--close", action="store_true", help="a small terminal in large type")
    a = ap.parse_args()
    if a.close:
        close_up()
    r = Renderer(a.shaders, a.macos, a.hollow)
    moves, length = session(a.rest)
    if not a.out.endswith(".gif"):
        Image.fromarray(r.frame(a.at, moves)).save(a.out)
        return
    ff = subprocess.Popen(
        ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
         "-i", "-", "-vf", "split[a][b];[a]palettegen=max_colors=96:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle",
         a.out], stdin=subprocess.PIPE)
    for n in range(int(length * FPS)):
        ff.stdin.write(r.frame(n / FPS, moves).tobytes())
    ff.stdin.close()
    if ff.wait():
        raise SystemExit("ffmpeg failed")


if __name__ == "__main__":
    main()
