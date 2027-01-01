// cursor_phosphor: the cursor is an electron beam, and the glass remembers it.
//
// Every character cell it crosses lights up like a block of inverse video and decays: white
// at first, then the colour of the tube, then a dim burn, no two at the same rate. On arrival the beam flares out along the scan line, like a set
// being switched on. At rest the tube idles: scan lines, a slow breath, and a refresh bar
// rolling through.

const float STRENGTH = 0.95; // 0 is off, 1 is loud
const float RESTING  = 0.80; // the glow around a resting cursor, 0 for none
const float SWEEP    = 0.13; // seconds the beam takes to cross a jump
const float DECAY    = 4.2;  // how fast the phosphor fades, higher is faster
const float LINES    = 7.0;  // scan lines per cursor height
const float ON_TEXT  = 0.30; // how much of it shows on top of text

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00), or iCurrentCursorColor.rgb to follow the cursor.
#define ACCENT vec3(0.30, 1.00, 0.50) // green

const float LAST = 1.3; // when the last of the burn is gone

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

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// How far along the path (0 to 1) a box of this half size last covered the point p, or -1.
float covered(vec2 p, vec2 a, vec2 ab, vec2 size) {
    // A path that does not move along an axis still needs something to divide by.
    vec2 way = mix(vec2(-1.0), vec2(1.0), step(0.0, ab)) * max(abs(ab), 0.01), d = p - a;
    vec2 u = (d - size) / way, v = (d + size) / way;
    vec2 near = min(u, v), far = max(u, v);
    float first = max(max(near.x, near.y), 0.0), last = min(min(far.x, far.y), 1.0);
    return first <= last ? last : -1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;
    float since = iTime - iTimeCursorChange;
    if (since < 0.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 a = old.xy + vec2(0.5, -0.5) * old.zw;
    vec2 b = cur.xy + vec2(0.5, -0.5) * cur.zw;
    vec2 ab = b - a, p = fragCoord - b;
    float trip = length(ab);
    float glow = 0.0, hot = 0.0;

    // Whole pixels per line, or the pattern shimmers.
    float pitch = max(2.0, floor(h / LINES + 0.5));
    float line = 0.5 + 0.5 * cos(6.2831853 * (p.y + 0.5) / pitch);
    float raster = mix(0.22, 1.0, line);

    // Nothing leaves the corridor of the jump except the flare on the cursor's own row.
    vec2 way = fragCoord - a - ab * clamp(dot(fragCoord - a, ab) / max(dot(ab, ab), 1.0), 0.0, 1.0);
    bool inside = dot(way, way) < 3.2 * h * h || abs(p.y) < h;
    if (since < LAST && trip > 0.1 * h && inside) {
        // The terminal's own cells. Bar and underline cursors are thin one way.
        vec2 cell = vec2(max(cur.z, 0.45 * cur.w), h);
        vec2 to = vec2(cur.x + 0.5 * cell.x, b.y), from = to - ab;
        vec2 id = floor((fragCoord - to) / cell + 0.5), mid = to + id * cell;
        float sweep = SWEEP * smoothstep(0.0, 4.0 * h, trip);
        float ending = 1.0 - smoothstep(0.7 * LAST, LAST, since);
        float s = covered(mid, from, ab, 0.5 * cell);
        float age = since - sweep * s;
        if (s >= 0.0 && age >= 0.0) {
            // Two phosphors in one: a flash that dies at once and a burn that lingers.
            float luck = hash(id + fract(iTimeCursorChange) * 53.0);
            float rate = DECAY * mix(1.0, 0.45 + 1.9 * luck, smoothstep(1.0 * h, 3.0 * h, trip));
            vec2 rim = 0.5 * cell - abs(fragCoord - mid);
            float block = smoothstep(0.0, 1.2, min(rim.x, rim.y));
            glow = (0.72 * exp(-rate * age) + 0.28 * exp(-1.3 * rate * age * age)) * ending * block;
            hot = exp(-16.0 * age) * block;
        }
        // Light spilling from the trail onto the glass.
        float wide = covered(fragCoord, a, ab, 0.5 * cell + 0.55 * h);
        float late = since - sweep * wide;
        if (wide >= 0.0 && late >= 0.0) {
            float u = clamp(dot(fragCoord - a, ab) / dot(ab, ab), 0.0, 1.0);
            vec2 q = max(abs(fragCoord - a - ab * u) - 0.5 * cell, 0.0);
            glow = max(glow, 0.24 * exp(-dot(q, q) / (0.07 * h * h)) * exp(-1.25 * DECAY * late) * ending);
        }
        // The flare along the scan line on arrival, wide at once and then drawn back in.
        float u = since - sweep;
        if (u > 0.0 && trip > 1.6 * h) {
            float reach = 11.0 * h * exp(-7.0 * u) * smoothstep(0.0, 0.03, u);
            float flare = exp(-abs(p.y) / (0.05 * h + 0.10 * h * exp(-20.0 * u)));
            flare *= (1.0 - smoothstep(0.25 * reach, reach + 1.0, abs(p.x))) * exp(-4.0 * u);
            glow = max(glow, flare);
            hot = max(hot, flare * exp(-6.0 * u));
        }
    }

    // The tube around a resting cursor.
    vec2 q = abs(p) - 0.5 * cur.zw;
    float edge = length(max(q, 0.0));
    if (RESTING > 0.0 && edge < 2.4 * h) {
        float up = Y_DOWN ? -p.y : p.y;
        float breath = 0.5 + 0.5 * sin(1.5 * iTime);
        float awake = smoothstep(0.1, 0.9, since);
        float halo = 0.42 * exp(-edge / (0.26 * h)) + 0.20 * exp(-edge * edge / (1.1 * h * h));
        // The refresh bar rolls down once every few seconds.
        float roll = mod(up / h + 0.9 * iTime, 5.2) - 2.6;
        float bar = exp(-5.0 * roll * roll);
        float tube = halo * (0.62 + 0.38 * breath + 0.9 * bar);
        // Inside the cell, for hollow cursors. A solid one covers this anyway.
        if (max(q.x, q.y) < 0.0) tube = 0.20 + 0.16 * breath + 0.25 * bar;
        glow = max(glow, RESTING * awake * tube);
    }

    float amt = glow * mix(raster, 1.0, 0.6 * hot);
    if (amt <= 0.003) return;
    // As it cools the colour deepens, the way a burn does.
    vec3 tube = lin(ACCENT) * mix(1.0, 0.45, light());
    vec3 color = mix(tube * mix(0.62, 1.0, smoothstep(0.0, 0.5, glow)), spark(), 0.8 * hot);
    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
