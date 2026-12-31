// cursor_lock: the cursor lands and gets acquired.
//
// Four corner brackets swing in from wide, square up and snap shut around the
// cursor, while hairlines along its row and column draw back into it. It is the
// quickest way to find the cursor after a jump. Typing only nudges the brackets.
//
// The arrival of a jump. Pairs with cursor_circuit (the route) and cursor_rain
// (the wake), in any order.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float DURATION = 0.70; // seconds, start to finish
const float SNAP     = 0.45; // fraction of that spent closing in
const float WIDE     = 1.7;  // how far out the brackets start, in cursor heights
const float HAIR     = 9.0;  // how far the hairlines reach, in cursor heights
const float ON_TEXT  = 0.40; // how much of it shows on top of text

vec3 lin(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Highlights move away from the background: white on dark themes, black on light.
vec3 spark() { return vec3(1.0 - step(0.2, dot(lin(iBackgroundColor), vec3(0.2126, 0.7152, 0.0722)))); }

float paper(vec4 b) {
    vec3 d = abs(b.rgb / max(b.a, 0.001) - lin(iBackgroundColor));
    return 1.0 - smoothstep(0.015, 0.14, max(d.r, max(d.g, d.b)));
}

float stroke(float d, float w) { return 1.0 - smoothstep(w - 0.5, w + 0.7, abs(d)); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;

    float t = (iTime - iTimeCursorChange) / DURATION;
    if (t < 0.0 || t >= 1.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 p = fragCoord - (cur.xy + vec2(0.5, -0.5) * cur.zw);
    vec2 q = abs(p);
    if (min(q.x, q.y) > 3.0 * h || max(q.x, q.y) > (HAIR + 1.0) * h) return;

    // 0 for a keystroke, 1 for a proper jump.
    float trip = distance(cur.xy + vec2(0.5, -0.5) * cur.zw, old.xy + vec2(0.5, -0.5) * old.zw);
    float jump = smoothstep(1.1 * h, 3.0 * h, trip);

    float close = clamp(t / SNAP, 0.0, 1.0);
    float open = pow(1.0 - close, 2.4);
    // One small overshoot after the snap, so it lands instead of stopping.
    float settle = clamp((t - SNAP) / 0.22, 0.0, 1.0);
    float bounce = 0.10 * sin(3.14159265 * settle) * (1.0 - settle);
    float fade = 1.0 - smoothstep(0.55, 1.0, t);

    // Brackets: the outline of a box, kept only near its corners.
    float turn = 0.6 * open * jump;
    vec2 r = abs(mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * p);
    float out_ = (0.16 + mix(0.12, WIDE, jump) * open + bounce * jump) * h;
    vec2 box = 0.5 * cur.zw + out_;
    vec2 e = r - box;
    float arm = (0.20 + 0.14 * open * jump) * h;
    float w = max(0.8, h / 22.0);
    float edge = stroke(max(e.x, e.y), w);
    float corner = smoothstep(-arm - 0.7, -arm + 0.7, min(e.x, e.y));
    float amt = edge * corner * fade * mix(0.45, 1.0, jump) * smoothstep(0.0, 0.08, t);

    // Hairlines: a thread along the row and the column, with a tick per cell.
    float far = HAIR * h * open;
    float across = min(q.x, q.y), down = max(q.x, q.y);
    vec2 inner = 0.5 * cur.zw + out_ + 0.25 * h;
    float start = q.x > q.y ? inner.x : inner.y;
    float thread = stroke(across, 0.5) * step(start, down) * (1.0 - smoothstep(0.5 * far, far + 1.0, down));
    float tick = abs(fract(down / h) - 0.5) * h;
    tick = stroke(0.5 * h - tick, 0.5) * step(across, 0.12 * h) * step(start, down) * step(down, far);
    // Eased in, so a run of quick jumps does not strobe the whole crosshair.
    amt = max(amt, max(0.55 * thread, 0.8 * tick) * jump * smoothstep(0.0, 0.14, t));

    // The moment it locks, the frame flashes.
    float flash = smoothstep(SNAP - 0.06, SNAP, t) * exp(-9.0 * max(t - SNAP, 0.0)) * jump;
    vec2 i = q - box;
    amt = max(amt, 0.16 * flash * (1.0 - smoothstep(-1.0, 0.5, max(i.x, i.y))));

    vec3 ink = lin(iCurrentCursorColor.rgb);
    ink = mix(ink, spark(), 0.15 + 0.55 * flash);

    // Leave the cursor itself alone.
    vec2 c = q - 0.5 * cur.zw;
    amt *= smoothstep(0.0, 1.0, max(c.x, c.y));

    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(ink, 1.0), clamp(amt, 0.0, 1.0));
}
