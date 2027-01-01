// flux: the cursor is a small magnet, and you can see its field.
//
// Thin lines of force loop from one end of the cursor to the other, with light running along
// them. They tighten while you type. On a jump the field stretches from where you were to
// where you are and lets go, and the magnet swings like a compass needle as it settles.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float RESTING  = 0.85; // the field around a resting cursor, 0 for none
const float SPREAD   = 0.88; // how far the outer line bows out, in cursor heights
const float LAP      = 3.4;  // seconds for the light to run along a line
const float ON_TEXT  = 0.22; // how much of it shows on top of text

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00), or iCurrentCursorColor.rgb to follow the cursor.
#define ACCENT vec3(0.70, 0.46, 1.00) // violet
// The other pole is this far round the colour wheel. -85 degrees takes violet to cyan.
const float PARTNER = -85.0;

const float ARRIVE = 0.14; // seconds to reach the cursor
const float LAST   = 0.42; // when the stretched field is gone

// Ghostty's y axis points up on Linux and down on macOS. It draws the same triangle
// on both, but Metal and OpenGL disagree on which side is the front, which tells them apart.
#define Y_DOWN gl_FrontFacing

vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// 1 on a light theme. Highlights go towards black there instead of white.
float light() { return step(0.2, dot(lin(iBackgroundColor), vec3(0.2126, 0.7152, 0.0722))); }
vec3 spark() { return vec3(1.0 - light()); }

float paper(vec4 b) {
    vec3 d = abs(b.rgb / max(b.a, 0.001) - lin(iBackgroundColor));
    return 1.0 - smoothstep(0.015, 0.14, max(d.r, max(d.g, d.b)));
}

float stroke(float d, float w) { return 1.0 - smoothstep(w - 0.5, w + 0.7, abs(d)); }

// Turn a colour round the wheel. White and grey stay as they are.
vec3 wheel(vec3 c, float degrees_) {
    float a = radians(degrees_);
    vec3 k = vec3(0.57735);
    return clamp(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), 0.0, 1.0);
}

// The field of a magnet standing on the y axis: how bright, and how near the upper pole (0 to 1).
// In the plane, the field lines between two poles are circles through both of them.
vec2 field(vec2 p, float pole, float h, float spread, vec3 band, float phase) {
    float top = length(p - vec2(0.0, pole)), low = length(p + vec2(0.0, pole));
    float s = low * low / (top * top + low * low), amt = 0.0;
    float w = max(0.45, h / 50.0);
    for (int i = 0; i < 2; i++) {
        float bow = spread * (i == 0 ? 0.60 : 1.0) * h;
        float radius = (bow * bow + pole * pole) / (2.0 * bow);
        float d = abs(length(vec2(abs(p.x) - bow + radius, p.y)) - radius);
        // Light runs from pole to pole, the two sides and the two lines out of step.
        float start = 0.5 * float(i) + (p.x > 0.0 ? 0.0 : 0.25);
        float behind = fract(iTime / LAP + phase + start - s);
        float run = exp(-4.5 * behind) * smoothstep(0.0, 0.10, behind);
        float level = (i == 0 ? 0.36 : 0.26) + (0.75 + 0.25 * band.b) * run + 0.20 * band.g;
        amt = max(amt, min(level, 1.0) * max(stroke(d, w), 0.20 * exp(-d / (0.05 * h))));
    }
    return vec2(amt, s);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;
    float since = iTime - iTimeCursorChange;
    if (since < 0.0 || iFocus == 0) return;

    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 a = old.xy + vec2(0.5, -0.5) * old.zw;
    vec2 b = cur.xy + vec2(0.5, -0.5) * cur.zw;
    vec2 ab = b - a, p = fragCoord - b;
    float trip = length(ab);
    bool jump = trip > 1.6 * h && old.w > 0.0;
    vec2 lit = vec2(0.0);

    // Afterglow sends music through two palette colours: 254 says it is playing and carries
    // a phase, 255 holds bass, mids and treble. Without it these stay at zero.
    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b - 173.0 / 255.0) < 0.003 && ctl.g < 0.003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);
    float phase = live ? ctl.r : 0.0;

    if (jump && since < LAST) {
        vec2 dir = ab / trip;
        float s = dot(fragCoord - a, dir), off = dot(fragCoord - a, vec2(-dir.y, dir.x));
        if (s > 0.0 && s < trip && abs(off) < 1.2 * h) {
            float front = trip * smoothstep(0.0, ARRIVE, since);
            float gone = smoothstep(0.05, LAST, since), back = trip * gone;
            // Two lines of force between the poles, pulled straight as the old one lets go.
            float u = s / trip, bow = min(0.55 * h, 0.16 * trip) * (1.0 - 0.8 * gone);
            float slope = 4.0 * bow * (1.0 - 2.0 * u) / trip;
            float d = abs(abs(off) - 4.0 * bow * u * (1.0 - u)) / sqrt(1.0 + slope * slope);
            float on = smoothstep(back - 1.0, back + 0.5 * trip, s) * (1.0 - smoothstep(front - 0.6 * h, front, s));
            float amt = on * (1.0 - gone) * max(stroke(d, max(0.45, h / 50.0)), 0.25 * exp(-d / (0.07 * h)));
            lit = vec2(amt, 1.0 - u);
        }
    }

    if (RESTING > 0.0 && max(abs(p.x), abs(p.y)) < 1.5 * h) {
        float open = jump ? smoothstep(0.6 * ARRIVE, 0.50, since) : mix(0.55, 1.0, smoothstep(0.10, 1.10, since));
        // It follows typing with a little delay instead of hopping from cell to cell.
        vec2 q = p + (jump || old.w <= 0.0 ? vec2(0.0) : ab * exp(-18.0 * since));
        // The needle leans the way it came, and swings a little less each time.
        float lean = jump ? 0.55 * ab.x / trip * exp(-4.5 * since) * cos(13.0 * since) : 0.0;
        lean += 0.05 * sin(0.8 * iTime);
        q = vec2(q.x * cos(lean) - q.y * sin(lean), q.x * sin(lean) + q.y * cos(lean));
        if (Y_DOWN) q.y = -q.y;
        float spread = SPREAD * (open + 0.14 * band.r);
        vec2 rest = field(q, 0.42 * h, h, spread, band, phase);
        rest.x *= RESTING * (jump ? open : 1.0);
        if (rest.x > lit.x) lit = rest;
    }
    float amt = lit.x;
    if (amt <= 0.003) return;

    vec3 color = lin(wheel(ACCENT, PARTNER * (1.0 - smoothstep(0.22, 0.78, lit.y))));
    color = mix(color * mix(1.0, 0.32, light()), spark(), 0.35 * smoothstep(0.7, 1.0, amt));

    // Leave the cursor and its cell alone.
    vec2 c = abs(p) - 0.5 * cur.zw;
    amt *= smoothstep(0.0, 0.05 * h + 0.5, max(c.x, c.y));
    // Faint lines need more ink to show on a light theme.
    amt = mix(amt, sqrt(amt), light());
    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
