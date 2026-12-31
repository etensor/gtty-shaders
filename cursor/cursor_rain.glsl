// cursor_rain: the cursor's path breaks into glyphs, and they fall.
//
// Every cell the cursor crossed lights up in turn, then lets a short column of
// code drip from it. The glyphs sit on the terminal's own character grid, which
// is measured from the cursor itself.
//
// The wake of a jump. Pairs with cursor_circuit (the route) and cursor_lock
// (the arrival), in any order.

const float STRENGTH = 0.85; // 0 is off, 1 is loud
const float DURATION = 0.95; // seconds until the last glyph is gone
const float SWEEP    = 0.12; // seconds to light the whole path
const float FALL     = 0.045; // seconds per row, going down
const float DROP     = 7.0;  // longest column, in rows
const float DENSITY  = 0.55; // share of the columns that carry glyphs
const float ON_TEXT  = 0.10; // how much of it shows in cells that hold text

// Sixteen 5x6 bitmaps, one bit per pixel, top left first.
const int GLYPHS[16] = int[16](
    35795487, 138582152, 210257892, 1044517856, 412431336, 320424930, 139432932, 105137758,
    1057505823, 71576554, 105139715, 71582389, 71465998, 69539906, 210271775, 210257457);

// Ghostty's y axis points up on Linux and down on macOS. It draws the same triangle
// on both, but Metal and OpenGL disagree on which side is the front, which tells them apart.
#define Y_DOWN gl_FrontFacing

vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Highlights move away from the background: white on dark themes, black on light.
vec3 spark() { return vec3(1.0 - step(0.2, dot(lin(iBackgroundColor), vec3(0.2126, 0.7152, 0.0722)))); }

// Dark themes often mute their green; bring half of the brightness back.
vec3 vivid(vec3 c) { return mix(c, c / max(max(c.r, max(c.g, c.b)), 0.02), 0.5 * spark().r); }

float paper(vec4 b) {
    vec3 d = abs(b.rgb / max(b.a, 0.001) - lin(iBackgroundColor));
    return 1.0 - smoothstep(0.015, 0.14, max(d.r, max(d.g, d.b)));
}

// How empty a whole cell is, so a glyph steps aside for a letter as one piece.
float vacant(vec2 corner, vec2 pitch) {
    float least = 1.0;
    for (int i = 0; i < 12; i++) {
        vec2 at = (vec2(float(i % 3), float(i / 3)) + 0.5) / vec2(3.0, 4.0);
        at.x += (i / 3) % 2 == 0 ? 0.08 : -0.08;
        vec2 px = corner + at * pitch;
        least = min(least, paper(texture(iChannel0, px / iResolution.xy)));
    }
    return least;
}

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Coverage of one glyph; uv runs 0 to 1 across the cell, downwards.
float glyph(int which, vec2 uv, vec2 cell) {
    vec2 g = (uv - vec2(0.08, 0.12)) / vec2(0.84, 0.76) * vec2(5.0, 6.0);
    ivec2 at = ivec2(floor(g));
    if (at.x < 0 || at.x > 4 || at.y < 0 || at.y > 5) return 0.0;
    float on = float((GLYPHS[which] >> (at.y * 5 + at.x)) & 1);
    // Leave a hairline between dots once they are big enough to show one.
    vec2 dot = cell * vec2(0.84, 0.76) / vec2(5.0, 6.0);
    vec2 edge = (0.5 - abs(fract(g) - 0.5)) * dot;
    return on * mix(1.0, smoothstep(0.0, 0.9, min(edge.x, edge.y)), smoothstep(2.0, 4.0, dot.x));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;

    float since = iTime - iTimeCursorChange;
    if (since < 0.0 || since >= DURATION || iFocus == 0 || iCursorVisible == 0) return;

    // Bar and underline cursors are thin one way, so get the cell from the other.
    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    vec2 cell = vec2(max(cur.z, 0.45 * cur.w), max(cur.w, 1.8 * cur.z));

    // Cell units from the cursor's top left corner, y downwards.
    vec2 grid = cell * vec2(1.0, Y_DOWN ? 1.0 : -1.0);
    vec2 home = cur.xy - vec2(0.0, Y_DOWN ? cur.w : 0.0);
    vec2 from = old.xy - vec2(0.0, Y_DOWN ? old.w : 0.0);
    vec2 g = (fragCoord - home) / grid;
    vec2 a = (from - home) / grid + 0.5;
    vec2 b = vec2(0.5);
    vec2 ab = b - a;
    float trip = length(ab);
    if (trip < 0.5) return;

    // Typing sheds a glyph or two; a real jump lets the columns run.
    float longest = mix(2.0, DROP, smoothstep(1.5, 8.0, trip));
    if (g.x < floor(min(a.x, b.x)) || g.x > floor(max(a.x, b.x)) + 1.0) return;
    if (g.y < floor(min(a.y, b.y)) || g.y > floor(max(a.y, b.y)) + 1.0 + longest) return;

    // The stretch of path inside this column, as a range of 0 to 1 along it.
    vec2 id = floor(g);
    vec2 span = vec2(0.0, 1.0);
    if (abs(ab.x) > 0.01) {
        vec2 cut = (vec2(id.x, id.x + 1.0) - a.x) / ab.x;
        span = clamp(vec2(min(cut.x, cut.y), max(cut.x, cut.y)), 0.0, 1.0);
    }
    vec2 rows = floor(a.y + ab.y * span + 0.001);
    float top = min(rows.x, rows.y), bottom = max(rows.x, rows.y);
    if (id.y < top) return;

    float seed = fract(iTimeCursorChange * 7.31) * 61.0;
    vec2 tag = id + seed;
    // Thin the columns out on a real jump, but never swallow a keystroke.
    float share = mix(1.0, DENSITY, smoothstep(1.5, 8.0, trip));
    if (hash(vec2(tag.x * 1.3, seed + (abs(ab.x) < 1.0 ? tag.y : 0.0))) > share) return;

    float below = max(id.y - bottom, 0.0);
    float reach = longest * (0.15 + 0.85 * hash(vec2(tag.x, seed)));
    if (below > reach) return;

    float along = clamp(dot(id + 0.5 - a, ab) / dot(ab, ab), span.x, span.y);
    float speed = FALL * (0.7 + 0.8 * hash(vec2(seed, tag.x)));
    float age = since - SWEEP * along * smoothstep(1.0, 6.0, trip) - below * speed;
    // The cell under the cursor belongs to the cursor.
    if (age < 0.0 || (id.x == 0.0 && id.y == 0.0)) return;

    // Each glyph flips to another now and then, as they do.
    float flip = floor(iTime * 9.0 + 8.0 * hash(tag.yx));
    int which = int(hash(tag + flip * 0.37) * 15.99);
    float ink = glyph(which, fract(g), cell);

    float life = exp(-5.5 * age) * (1.0 - below / (longest + 1.5));
    life *= 1.0 - smoothstep(0.65 * DURATION, DURATION, since);
    life *= 0.55 + 0.45 * hash(tag * 1.7);
    float head = exp(-22.0 * age);

    vec3 green = vivid(lin(iPalette[10]));
    vec3 color = mix(green, mix(green, spark(), 0.8), head * ink);
    // A trace of light in the cell itself, so the column reads as one thing.
    float amt = ink * clamp(1.5 * life + 0.5 * head, 0.0, 1.0) + 0.04 * life;
    amt *= STRENGTH * mix(ON_TEXT, 1.0, vacant(home + id * grid, grid));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
