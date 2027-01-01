// soliton: the cursor is a nucleus, with three electrons in orbit.
//
// Each electron draws its own orbit as it goes: a bright point, a fading tail, and a hair of
// line where it will pass next. On a jump they leave together, braid across, and fall back
// into orbit where the cursor lands.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float RESTING  = 0.90; // the orbits around a resting cursor, 0 for none
const float REACH    = 0.84; // from the centre to the far end of an orbit, in cursor heights
const float LAP      = 4.2;  // seconds for an electron to go round
const float ON_TEXT  = 0.22; // how much of it shows on top of text

// One colour for each electron.
const vec3 ICE  = vec3(0.45, 0.84, 1.00);
const vec3 GOLD = vec3(1.00, 0.78, 0.42);
const vec3 MINT = vec3(0.50, 0.96, 0.72);

const float ARRIVE = 0.20; // seconds to reach the cursor
const float LAST   = 0.45; // when their wake is gone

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

vec3 tint(int i) { return lin(i == 0 ? ICE : (i == 1 ? GOLD : MINT)); }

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

    // Afterglow sends music through two palette colours: 254 says it is playing, 255 holds
    // bass, mids and treble. Without it these stay at zero.
    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b - 173.0 / 255.0) < 0.003 && ctl.g < 0.003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);

    float w = max(0.42, h / 52.0), size = max(1.15, h / 17.0);
    vec3 sum = vec3(0.0);
    float total = 0.0, amt = 0.0, hot = 0.0;

    if (jump && since < LAST) {
        vec2 dir = ab / trip;
        float s = dot(fragCoord - a, dir), off = dot(fragCoord - a, vec2(-dir.y, dir.x));
        if (s > 0.0 && s < trip && abs(off) < 0.8 * h) {
            float fade = 1.0 - smoothstep(ARRIVE, LAST, since), k = 6.2831853 / (7.0 * h);
            float wide = 0.26 * h * smoothstep(0.0, 2.0 * h, s) * smoothstep(0.0, 2.0 * h, trip - s);
            for (int i = 0; i < 3; i++) {
                float turn = k * s + 2.0943951 * float(i);
                float d = abs(off - wide * sin(turn)) / sqrt(1.0 + pow(wide * k * cos(turn), 2.0));
                // They leave a moment apart, each pulling a tail of its own.
                float front = trip * smoothstep(0.0, ARRIVE, since - 0.02 * float(i)), gap = front - s;
                // The tail keeps moving after they land, so it drains into the cursor.
                float past = max(gap, 0.0) + 0.8 * trip * smoothstep(ARRIVE, LAST, since);
                float tail = smoothstep(-0.5, 0.5, gap) * exp(-past / (0.13 * trip + 1.2 * h));
                float tip = stroke(length(vec2(gap, d)), size) * step(front, trip - 1.0);
                float one = fade * max(tip, 0.75 * tail * stroke(d, w));
                sum += tint(i) * one; total += one; amt = max(amt, one); hot = max(hot, fade * tip);
            }
        }
    }

    if (RESTING > 0.0 && max(abs(p.x), abs(p.y)) < 1.3 * h) {
        float open = jump ? smoothstep(0.7 * ARRIVE, 0.60, since) : mix(0.84, 1.0, smoothstep(0.10, 0.90, since));
        // They follow typing with a little delay instead of hopping from cell to cell.
        vec2 q = p + (jump || old.w <= 0.0 ? vec2(0.0) : ab * exp(-18.0 * since));
        vec2 radii = vec2(1.0, 0.36) * REACH * h * mix(0.35, 1.0, open);
        float here = RESTING * (jump ? open : 1.0);
        for (int i = 0; i < 3; i++) {
            float k = float(i), lean = 0.5235988 + 1.0471976 * k + 0.05 * iTime;
            vec2 axis = vec2(cos(lean), sin(lean));
            vec2 o = vec2(dot(q, axis), dot(q, vec2(-axis.y, axis.x))), e = o / radii;
            float r = max(length(e), 0.05);
            float d = abs(r - 1.0) * r / max(length(e / radii), 1e-4);
            float at = 6.2831853 * (iTime / LAP * (1.0 + 0.09 * k) + k / 3.0);
            float behind = fract((at - atan(e.y, e.x)) / 6.2831853);
            float tail = exp(-(5.0 - 2.0 * band.g) * behind);
            float one = (0.12 + 0.66 * tail) * stroke(d, w);
            float far = length(o - radii * vec2(cos(at), sin(at)));
            float tip = stroke(far, size);
            one = max(one, max(tip, (0.22 + 0.25 * band.b) * exp(-far * far / (0.011 * h * h))));
            one *= here;
            sum += tint(i) * one; total += one; amt = max(amt, one); hot = max(hot, here * tip);
        }
        // The cloud around the nucleus, only there for the bass.
        vec2 n = max(abs(p) - 0.5 * cur.zw, 0.0);
        float cloud = 0.20 * band.r * here * exp(-length(n) / (0.10 * h));
        sum += lin(ICE) * cloud; total += cloud; amt = max(amt, cloud);
    }
    if (amt <= 0.003) return;

    vec3 color = sum / total * mix(1.0, 0.32, light());
    color = mix(color, spark(), (0.45 + 0.25 * band.b) * hot);

    // Leave the cursor and its cell alone.
    vec2 c = abs(p) - 0.5 * cur.zw;
    amt *= smoothstep(0.0, 0.05 * h + 0.5, max(c.x, c.y));
    // Faint lines need more ink to show on a light theme.
    amt = mix(amt, sqrt(amt), light());
    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
