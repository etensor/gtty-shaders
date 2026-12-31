// threebody: three suns chasing each other along one figure eight.
//
// Three equal masses under Newtonian gravity are chaotic almost everywhere. One
// exception, found by Moore in 1993 and proved by Chenciner and Montgomery in
// 2000, has all three following the same closed curve a third of a period apart.
// A shader has no memory to integrate with, so the equations of motion were
// solved beforehand and reduced to a six-term Fourier series, good to one part
// in a thousand.
//
// The lines are equipotentials of the combined field, flowing downhill. The
// cursor is a fourth mass: it bends them, and hits harder when you type. Text
// close to a sun is lensed by it.
//
// ghostfx: screen

const float STRENGTH = 0.50; // 0 is off, 1 is loud
const float PERIOD   = 26.0; // seconds per lap
const float LENS     = 1.2;  // how far gravity drags the text, 0 for none
const float CURSOR_M = 0.10; // resting mass of the cursor, where a sun is 1
const int   TAIL     = 6;    // segments in each comet tail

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

vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }

// The figure eight, from e^(iwt). Higher harmonics come from squaring and
// multiplying, so a point costs no trigonometry at all.
vec2 eight(vec2 e1) {
    vec2 e2 = cmul(e1, e1), e4 = cmul(e2, e2);
    vec2 e5 = cmul(e4, e1), e7 = cmul(e5, e2), e8 = cmul(e4, e4);
    return vec2(-1.10084 * e1.y + 0.02539 * e5.y + 0.00588 * e7.y,
                -0.33881 * e2.y - 0.05596 * e4.y + 0.00300 * e8.y);
}

float segment(vec2 p, vec2 a, vec2 b) {
    vec2 ab = b - a;
    return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

// Dark gradients band at eight bits, so nudge each pixel by under one level.
vec3 dither(vec3 c, vec2 at) {
    float n = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))) - 0.5;
    return max(c + n / 255.0 * 1.6 * sqrt(max(c, 0.0)), 0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 res = iResolution.xy;
    float px = 2.1 / res.y; // one pixel, in orbit units
    float turn = iTime * 0.015;
    mat2 spin = mat2(cos(turn), -sin(turn), sin(turn), cos(turn));
    vec2 p = spin * ((fragCoord - 0.5 * res) * px);

    float since = max(iTime - iTimeCursorChange, 0.0);
    float kick = exp(-3.0 * since);
    vec2 source = iCurrentCursor.xy + vec2(0.5 * iCurrentCursor.z, -0.5 * iCurrentCursor.w);
    vec2 before = iPreviousCursor.xy + vec2(0.5 * iPreviousCursor.z, -0.5 * iPreviousCursor.w);
    vec2 caret = spin * ((mix(source, before, exp(-9.0 * since)) - 0.5 * res) * px);

    vec3 tint[3];
    tint[0] = lin(iPalette[3]);
    tint[1] = lin(iPalette[6]);
    tint[2] = lin(iPalette[5]);

    // Sum the field: potential, its gradient, and whose territory this is.
    float potential = 0.0, core = 0.0, tail = 0.0, claim = 0.0;
    vec2 pull = vec2(0.0), bend = vec2(0.0);
    vec3 ink = vec3(0.0);
    float wt = 6.2831853 * iTime / PERIOD;
    const vec2 BACK = vec2(0.9887711, -0.1494381); // e^(-0.15i), one step of tail

    for (int i = 0; i < 3; i++) {
        float ph = wt + float(i) * 2.0943951;
        vec2 e = vec2(cos(ph), sin(ph));
        vec2 body = eight(e);
        vec2 d = body - p;
        float r2 = dot(d, d) + 0.0012;
        float r = sqrt(r2);
        potential += 1.0 / r;
        pull += d / (r2 * r);
        bend += d / (r2 + 0.02) * exp(-r2 * 14.0);
        float w = 1.0 / (r2 * r2 + 0.01);
        core += exp(-r2 * 900.0) + 0.35 * exp(-r2 * 70.0);

        // A tail is never longer than this, so distant pixels skip it.
        if (r2 < 1.35) {
            vec2 a = body;
            for (int j = 0; j < TAIL; j++) {
                e = cmul(e, BACK);
                vec2 b = eight(e);
                float fade = 1.0 - (float(j) + 0.5) / float(TAIL);
                float t = fade * exp(-segment(p, a, b) / (0.004 + 0.012 * fade));
                tail = max(tail, t);
                w += 60.0 * t;
                a = b;
            }
        }
        ink += tint[i] * w;
        claim += w;
    }

    vec2 dc = caret - p;
    float rc2 = dot(dc, dc) + 0.0012;
    float mass = CURSOR_M * (1.0 + 4.0 * kick);
    potential += mass / sqrt(rc2);
    pull += mass * dc / (rc2 * sqrt(rc2));
    float near = mass * 0.5 / (rc2 * rc2 + 0.01);
    ink = (ink + lin(iCursorColor) * near) / (claim + near);

    // Lensing: look up the text a little closer to the sun than it really is.
    vec2 shift = (bend * spin) * LENS;
    vec4 base = texture(iChannel0, (fragCoord + shift) / res);
    fragColor = base;
    float blank = paper(base);
    if (blank <= 0.0) return;
    blank *= quiet(fragCoord + shift);

    // Equipotentials, evenly spaced in log(potential) and one pixel wide
    // everywhere because the gradient is known exactly.
    float level = 5.0 * log2(potential) - iTime * 0.12;
    float slope = 5.0 * 1.442695 * length(pull) / potential * px;
    float line = (0.5 - abs(fract(level) - 0.5)) / max(slope, 1e-5);
    line = (1.0 - smoothstep(0.3, 1.5, line)) * (1.0 - smoothstep(0.12, 0.4, slope));
    float depth = clamp(0.25 * potential - 0.2, 0.0, 1.0);

    float amt = line * (0.30 + 0.5 * depth + 0.5 * kick * exp(-rc2 * 6.0));
    amt += 0.10 * depth + 0.75 * tail + 1.4 * core;
    ink = mix(ink, vec3(1.0), clamp(core - 0.45, 0.0, 0.6));

    amt = clamp(amt * STRENGTH, 0.0, 1.0) * blank;
    fragColor = mix(base, vec4(ink, 1.0), amt);
    fragColor.rgb = dither(fragColor.rgb, fragCoord);
}
