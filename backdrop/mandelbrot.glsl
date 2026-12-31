// mandelbrot: your cursor walks the edge of the Mandelbrot set.
//
// Every point c of the Mandelbrot set names a Julia set: the boundary between
// orbits of z -> z^2 + c that escape and orbits that never do. The interesting
// ones live on the edge, so c rides the rim of the main cardioid,
//
//     c(a) = e^(ia)/2 - e^(2ia)/4
//
// drifting slowly on its own and swinging as the cursor crosses the line. The
// small map in the corner is the Mandelbrot set itself, with a dot marking c.
//
// ghostfx: screen

const float STRENGTH = 0.34;  // 0 is off, 1 is loud
const float DRIFT    = 0.045; // how fast c travels when you are idle
const float SWING    = 0.9;   // radians of cardioid per screen width typed
const float MAP_SIZE = 0.15;  // corner map height as a share of the window, 0 hides it
const int   STEPS    = 56;

// Ghostty blends in linear light, but hands theme colours over sRGB-encoded.
// Ghostty's y axis points up on Linux and down on macOS. It draws the same triangle
// on both, but Metal and OpenGL disagree on which side is the front, which tells them apart.
#define Y_DOWN gl_FrontFacing

vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// 1 on empty background, 0 on glyphs, so text is never painted over.
float paper(vec4 b) {
    vec3 d = abs(b.rgb / max(b.a, 0.001) - lin(iBackgroundColor));
    return 1.0 - smoothstep(0.015, 0.14, max(d.r, max(d.g, d.b)));
}

// Falls off around text as well as on it, so words sit in a pool of calm.
float quiet(vec2 at) {
    float h = 0.4 * max(iCurrentCursor.w, 14.0);
    float sum = paper(texture(iChannel0, (at + vec2(h, 0.5 * h)) / iResolution.xy));
    sum += paper(texture(iChannel0, (at + vec2(-h, -0.5 * h)) / iResolution.xy));
    sum += paper(texture(iChannel0, (at + vec2(-0.5 * h, h)) / iResolution.xy));
    sum += paper(texture(iChannel0, (at + vec2(0.5 * h, -h)) / iResolution.xy));
    return mix(0.15, 1.0, smoothstep(0.45, 1.0, sum / 4.0));
}

vec2 csq(vec2 z) { return vec2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y); }
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }

vec2 cardioid(float a) {
    return 0.5 * vec2(cos(a), sin(a)) - 0.25 * vec2(cos(2.0 * a), sin(2.0 * a));
}

// Iterates z -> z^2 + c carrying the derivative along, which turns escape time
// into a true distance to the set: that is what keeps the filaments hairline
// thin at any size. Returns (distance, smooth iteration count, orbit trap).
// `self` is 1 for the Mandelbrot set, where dc/dc adds 1 to every derivative.
vec3 escape(vec2 z, vec2 c, vec2 dz, float self, int steps) {
    float trap = 1e9;
    for (int i = 0; i < steps; i++) {
        dz = 2.0 * cmul(z, dz) + vec2(self, 0.0);
        z = csq(z) + c;
        float m = dot(z, z);
        trap = min(trap, m);
        if (m > 256.0) {
            float r = sqrt(m);
            float n = float(i) + 1.0 - log2(log2(r) / 4.0);
            return vec3(r * log(r) / max(length(dz), 1e-9), n, trap);
        }
    }
    return vec3(0.0, -1.0, trap);
}

// Dark gradients band at eight bits, so nudge each pixel by under one level.
vec3 dither(vec3 c, vec2 at) {
    float n = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))) - 0.5;
    return max(c + n / 255.0 * 1.6 * sqrt(max(c, 0.0)), 0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 res = iResolution.xy;
    vec4 base = texture(iChannel0, fragCoord / res);
    fragColor = base;
    float blank = paper(base);
    if (blank <= 0.0) return;
    blank *= quiet(fragCoord);

    // Ease from where the cursor was, so a carriage return glides back.
    float since = max(iTime - iTimeCursorChange, 0.0);
    float column = mix(iCurrentCursor.x, iPreviousCursor.x, exp(-5.0 * since)) / res.x;
    float kick = exp(-3.5 * since);
    float a = 1.9 + iTime * DRIFT + column * SWING;
    vec2 c = cardioid(a) * 1.025;

    vec3 cool = lin(iPalette[4]), warm = lin(iPalette[5]), hot = lin(iCursorColor);

    float px = 2.5 / res.y;
    vec2 p = (fragCoord - 0.5 * res) * px;
    float s = sin(iTime * 0.02), k = cos(iTime * 0.02);
    p = mat2(k, -s, s, k) * p;

    vec3 e = escape(p, c, vec2(1.0, 0.0), 0.0, STEPS);
    vec3 ink;
    float amt;
    if (e.y < 0.0) {
        ink = mix(cool, warm, sqrt(clamp(e.z, 0.0, 1.0)));
        amt = 0.16 + 0.25 * exp(-9.0 * sqrt(e.z));
    } else {
        float line = exp(-e.x / (1.6 * px));
        float halo = exp(-e.x * 11.0);
        float bands = 0.5 + 0.5 * cos(6.2832 * e.y);
        ink = mix(cool, warm, 0.5 + 0.5 * sin(e.y * 0.35 - iTime * 0.25));
        ink = mix(ink, hot, line * (0.35 + 0.65 * kick));
        amt = 0.75 * line + (0.28 + 0.3 * kick) * halo + 0.05 * bands * exp(-e.x * 3.0);
    }

    // The map: which Julia set is this? The one the dot is sitting on.
    float side = MAP_SIZE * res.y;
    vec2 m = vec2(fragCoord.x, Y_DOWN ? res.y - fragCoord.y : fragCoord.y);
    m -= vec2(res.x - side * 1.25, side * 0.2);
    if (MAP_SIZE > 0.0 && m.x > 0.0 && m.y > 0.0 && m.x < side * 1.1 && m.y < side) {
        float mpx = 2.5 / side;
        vec2 mc = vec2(m.x * mpx - 2.05, m.y * mpx - 1.25);
        vec3 b = escape(vec2(0.0), mc, vec2(0.0), 1.0, 40);
        float rim = b.y < 0.0 ? 0.0 : exp(-b.x / (1.2 * mpx));
        float dotR = length(mc - c) / mpx;
        float pin = 1.0 - smoothstep(2.0, 3.5, dotR);
        float ring = exp(-pow((dotR - 5.0 - 14.0 * (1.0 - kick)) / 1.5, 2.0)) * kick;
        ink = mix(mix(cool, warm, 0.3), hot, max(pin, ring));
        amt = max(max(0.7 * rim, b.y < 0.0 ? 0.18 : 0.0), 2.0 * max(pin, ring));
    }

    amt = clamp(amt * STRENGTH, 0.0, 1.0) * blank;
    fragColor = mix(base, vec4(ink, 1.0), amt);
    fragColor.rgb = dither(fragColor.rgb, fragCoord);
}
