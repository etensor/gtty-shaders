// cursor_energy: the cursor stands in a small portal, and travels through it.
//
// Two strands of light are woven into a ring around the cursor. A jump closes the ring where
// you were, carries the two strands across in one long wave, and opens it where you are.
// While you type the ring draws in and follows along. At rest it opens and turns.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float RESTING  = 0.85; // the portal, 0 for none
const float ON_TEXT  = 0.22; // how much of it shows on top of text

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00), or iCurrentCursorColor.rgb to follow the cursor.
#define ACCENT vec3(1.00, 0.90, 0.38) // gold
// The light turns this far round the colour wheel as it dims. 60 degrees takes gold to green.
const float PARTNER = 60.0;

const float ARRIVE = 0.16; // seconds to reach the cursor
const float LAST   = 0.55; // when the strands are gone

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

// Two strands woven into an oval, as light. It opens from 0 to 1.
float portal(vec2 p, vec2 cell, float h, float open) {
    vec2 radii = (0.5 * cell + vec2(0.33, 0.27) * h) * mix(0.60, 1.0, open);
    vec2 e = p / radii;
    float r = length(e);
    if (r > 2.2 || r < 0.3) return 0.0;
    float edge = (r - 1.0) * r / max(length(e / radii), 1e-4);
    float angle = atan(e.y, e.x);
    // Three waves to a turn, the second strand half a wave behind the first.
    float weave = 0.040 * h * sin(3.0 * angle + 1.1 * iTime);
    float w = max(0.45, h / 48.0);
    float d1 = abs(edge - weave), d2 = abs(edge + weave);
    // Light goes round each of them, slowly, in opposite directions.
    float one = 0.38 + 0.62 * pow(0.5 + 0.5 * cos(angle - 1.3 * iTime), 2.0);
    float two = 0.38 + 0.62 * pow(0.5 + 0.5 * cos(angle + 0.9 * iTime + 2.0), 2.0);
    float glow = 0.27 * (one * exp(-d1 / (0.065 * h)) + two * exp(-d2 / (0.065 * h)));
    return max(max(stroke(d1, w) * one, stroke(d2, w) * two), glow);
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
    float trip = length(ab), amt = 0.0;
    bool jump = trip > 1.6 * h;

    if (jump && since < LAST) {
        vec2 dir = ab / trip;
        float s = dot(fragCoord - a, dir), off = dot(fragCoord - a, vec2(-dir.y, dir.x));
        if (s > -h && s < trip + h && abs(off) < 1.2 * h) {
            float go = smoothstep(0.0, ARRIVE, since), gone = smoothstep(0.06, LAST, since);
            float front = trip * go, back = trip * gone;
            // Whole waves, so both strands leave from the cursor and end in it.
            float waves = max(1.0, floor(trip / (9.0 * h) + 0.5));
            float k = 3.14159265 * 2.0 * waves / trip;
            float amp = 0.30 * h * smoothstep(0.0, 3.0 * h, s) * smoothstep(0.0, 3.0 * h, trip - s) * (1.0 - 0.7 * gone);
            float y = amp * sin(k * s), lean = sqrt(1.0 + pow(amp * k * cos(k * s), 2.0));
            float w = max(0.5, h / 44.0);
            float d = min(abs(off - y), abs(off + y)) / lean;
            float live = smoothstep(back - 1.0, back + 0.5 * trip, s) * (1.0 - smoothstep(front - 0.6 * h, front, s));
            amt = live * (1.0 - gone) * max(stroke(d, w), 0.30 * exp(-d / (0.10 * h)));
        }
        // The portal left behind closes.
        float shut = 1.0 - smoothstep(0.0, 0.20, since);
        if (shut > 0.0) amt = max(amt, RESTING * shut * portal(fragCoord - a, old.zw, h, shut));
    }

    if (RESTING > 0.0 && max(abs(p.x), abs(p.y)) < 2.4 * h) {
        float open = jump ? smoothstep(0.7 * ARRIVE, 0.60, since) : mix(0.40, 1.0, smoothstep(0.15, 1.10, since));
        // It follows typing with a little delay instead of hopping from cell to cell.
        vec2 lag = jump ? vec2(0.0) : -ab * exp(-16.0 * since);
        amt = max(amt, RESTING * open * portal(p - lag, cur.zw, h, open));
    }
    if (amt <= 0.003) return;

    // Gold where it is bright, green where it fades.
    vec3 color = lin(mix(wheel(ACCENT, PARTNER), ACCENT, smoothstep(0.10, 0.45, amt)));
    color = mix(color * mix(1.0, 0.45, light()), spark(), 0.35 * smoothstep(0.7, 1.0, amt));

    // Leave the cursor and its cell alone.
    vec2 c = abs(p) - 0.5 * cur.zw;
    amt *= smoothstep(0.0, 0.08 * h + 1.0, max(c.x, c.y));
    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
