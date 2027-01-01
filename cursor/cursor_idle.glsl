// cursor_idle: something quiet for the cursor to do while you think.
//
// Nothing happens while you type. When you stop, a soft light starts to breathe behind the
// cursor and two glints travel round its outline.
//
// It draws no trail, so it pairs with any shader that does. Put it anywhere in the stack.

const float STRENGTH = 0.85; // 0 is off, 1 is loud
const float REST     = 0.9;  // seconds of quiet before it starts
const float BREATH   = 4.2;  // seconds per breath
const float LAP      = 3.6;  // seconds for a glint to go round
const float ON_TEXT  = 0.30; // how much of it shows on top of text

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00).
#define ACCENT iCurrentCursorColor.rgb // the colour of your cursor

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

// Distance to a rounded box around the cursor, this much larger than it.
float outline(vec2 p, vec2 size, float grow, float corner) {
    vec2 q = abs(p) - size - grow + corner;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
}

// Where on the outline the nearest point is, 0 to 1, at an even speed all the way round.
float along(vec2 p, vec2 size) {
    vec2 q = clamp(p, -size, size), e = size - abs(q);
    float lap = 4.0 * (size.x + size.y), at;
    if (e.x < e.y) at = q.x > 0.0 ? size.y + q.y : 3.0 * size.y + 2.0 * size.x - q.y;
    else at = q.y > 0.0 ? 2.0 * size.y + size.x - q.x : 4.0 * size.y + 3.0 * size.x + q.x;
    return at / lap;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;
    float still = iTime - iTimeCursorChange - REST;
    if (still <= 0.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 p = fragCoord - (cur.xy + vec2(0.5, -0.5) * cur.zw), size = 0.5 * cur.zw;
    float edge = outline(p, size, 0.0, 0.0);
    if (edge > 0.9 * h) return;

    float in_ = smoothstep(0.0, 1.2, still);
    float w = max(0.7, h / 28.0);

    // Breathing in is quicker than breathing out, as it is for us.
    float t = fract(still / BREATH);
    float breath = t < 0.4 ? smoothstep(0.0, 0.4, t) : 1.0 - smoothstep(0.4, 1.0, t);
    float outside = max(edge, 0.0);
    float amt = (0.10 + 0.32 * breath) * exp(-outside / (0.13 * h));

    // The two glints, each with a tail.
    float frame = outline(p, size, 0.17 * h, 0.12 * h);
    float at = along(p, size + 0.17 * h);
    float behind = fract(still / LAP - at);
    behind = min(behind, fract(still / LAP - at + 0.5));
    float glint = exp(-13.0 * behind) * smoothstep(0.0, 0.02, behind);
    // Their glow starts softly, or its front edge would show as a cut.
    float near = stroke(frame, w) + 0.45 * exp(-abs(frame) / (0.08 * h)) * smoothstep(0.0, 0.07, behind);
    amt = max(amt, near * (0.10 + 0.90 * glint));
    float hot = 0.8 * stroke(frame, w) * exp(-32.0 * behind) * smoothstep(0.0, 0.02, behind);

    vec3 color = lin(ACCENT) * mix(1.0, 0.6, light());
    color = mix(color, spark(), hot);
    // Behind the cursor and behind the text.
    amt *= in_ * STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    if (edge < 0.0) amt *= 0.5 * paper(base);
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
