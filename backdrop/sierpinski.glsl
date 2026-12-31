// sierpinski: an endless fall into a triangle, computed with carry bits.
//
// Write a point as two binary numbers (u, v) along the sides of a triangle. It
// belongs to the Sierpinski gasket exactly when u AND v == 0, the same rule that
// draws Pascal's triangle mod 2 and the cellular automaton Rule 90. The first
// bit where both are 1 says which hole you fell in.
//
// Doubling the picture about a corner reproduces it, so the zoom never ends and
// never repeats a seam. Six wedges share that corner and fill the plane.
//
// Each keystroke sends a shock outward from the cursor, lighting what it crosses.
//
// ghostfx: screen

const float STRENGTH = 0.32; // 0 is off, 1 is loud
const float ZOOM     = 16.0; // seconds to double in size
const float SPIN     = 0.02; // radians per second
const int   DEPTH    = 11;   // generations of triangles

vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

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

    const float SIXTH = 1.0471976;
    const float TALL = 0.8660254; // height of a unit equilateral triangle

    vec2 p = (fragCoord - 0.5 * res) / (0.5 * res.y);
    float doublings = iTime / ZOOM;
    // Size of the outermost triangle. Always bigger than the window.
    float size = 5.0 * exp2(fract(doublings));

    float r = length(p);
    float ang = mod(atan(p.y, p.x) + iTime * SPIN, SIXTH);
    vec2 q = r * vec2(cos(ang), sin(ang));
    // Oblique coordinates along the two sides of the wedge.
    float v = q.y / TALL;
    float u = q.x - 0.5 * v;
    u /= size;
    v /= size;

    // Shift the bits out one at a time until both are set.
    int hole = -1;
    for (int i = 0; i < DEPTH; i++) {
        u *= 2.0;
        v *= 2.0;
        size *= 0.5;
        if (u >= 1.0) u -= 1.0;
        else if (v >= 1.0) v -= 1.0;
        else if (u + v >= 1.0) { hole = i; break; }
    }

    float since = max(iTime - iTimeCursorChange, 0.0);
    vec2 source = iCurrentCursor.xy + vec2(0.5 * iCurrentCursor.z, -0.5 * iCurrentCursor.w);
    float reach = length(fragCoord - source) / res.y;
    float shock = exp(-pow((reach - 0.9 * since) / 0.07, 2.0)) * exp(-2.2 * since);
    // What the shock has passed keeps glowing for a moment.
    float ember = smoothstep(0.0, 0.05, 0.9 * since - reach) * exp(-3.0 * since) * 0.5;
    float lit = shock + ember;

    vec3 hot = lin(iCursorColor);
    vec3 ink = hot;
    float amt = 0.05; // dust finer than a pixel
    if (hole >= 0) {
        // Barycentric distance to the nearest edge, in pixels.
        float edge = min(min(1.0 - u, 1.0 - v), u + v - 1.0);
        float px = edge * TALL * size * 0.5 * res.y;
        float across = size * 0.5 * res.y;
        // A hole keeps its colour as it grows: identity, not depth.
        int id = int(mod(float(hole) + floor(doublings), 3.0));
        ink = lin(iPalette[id == 0 ? 4 : id == 1 ? 6 : 5]);
        float line = 1.0 - smoothstep(0.6, 1.8, px);
        float inner = exp(-px / (0.09 * across + 1.0));
        // Tiny triangles would shimmer, so they dissolve into the dust.
        float seen = smoothstep(3.0, 14.0, across);
        amt = mix(0.05, 0.42 * line + 0.26 * inner + 0.03, seen);
        ink = mix(ink, hot, clamp(lit, 0.0, 0.85));
    }

    // Big triangles recede so the eye stays on the text, not the giant edges.
    amt *= mix(0.65, 1.0, exp(-r * 0.5));
    amt = clamp(amt * STRENGTH * (1.0 + 2.2 * lit), 0.0, 1.0) * blank;
    fragColor = mix(base, vec4(ink, 1.0), amt);
    fragColor.rgb = dither(fragColor.rgb, fragCoord);
}
