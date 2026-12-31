// cursor_circuit: a jump is routed like a track on a circuit board.
//
// The path leaves straight, makes one 45 degree run and arrives straight, the
// way a board is laid out. A pulse runs down it to the cursor, two shorter
// tracks ride alongside between their vias, and the copper lifts off behind.
//
// The route of a jump. Pairs with cursor_rain (the wake) and cursor_lock (the
// arrival), in any order. Typing does not trigger it.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float DURATION = 0.55; // seconds, start to finish
const float ARRIVE   = 0.36; // fraction of that the pulse spends travelling
const float MIN_TRIP = 1.6;  // shortest jump that draws, in cursor heights
const float SPACING  = 0.30; // gap between tracks, in cursor heights
const float ON_TEXT  = 0.45; // how much of it shows on top of text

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

// Nearest point on a leg, as (signed distance, length travelled). Keeps the best.
void leg(vec2 p, vec2 a, vec2 b, inout float run, inout vec2 best) {
    vec2 ab = b - a;
    float len = length(ab);
    if (len < 0.01) return;
    vec2 dir = ab / len, ap = p - a;
    float s = clamp(dot(ap, dir), 0.0, len);
    float d = length(ap - dir * s);
    float side = dir.x * ap.y - dir.y * ap.x < 0.0 ? -1.0 : 1.0;
    if (d < abs(best.x)) best = vec2(d * side, run + s);
    run += len;
}

float stroke(float d, float w) { return 1.0 - smoothstep(w - 0.5, w + 0.7, abs(d)); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;

    float t = (iTime - iTimeCursorChange) / DURATION;
    if (t < 0.0 || t >= 1.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 a = old.xy + vec2(0.5, -0.5) * old.zw;
    vec2 b = cur.xy + vec2(0.5, -0.5) * cur.zw;
    vec2 d = b - a, m = abs(d);
    if (dot(d, d) < MIN_TRIP * MIN_TRIP * h * h) return;

    // The route never leaves the box between the two ends.
    vec2 away = max(min(a, b) - fragCoord, fragCoord - max(a, b));
    if (max(away.x, away.y) > 1.2 * h) return;

    // Straight, 45 degrees across the short axis, straight.
    float diag = min(m.x, m.y);
    vec2 lead = m.x > m.y ? vec2(0.5 * (d.x - sign(d.x) * diag), 0.0)
                          : vec2(0.0, 0.5 * (d.y - sign(d.y) * diag));
    vec2 p1 = a + lead, p2 = b - lead;
    float total = 0.0;
    vec2 at = vec2(1e5, 0.0);
    leg(fragCoord, a, p1, total, at);
    leg(fragCoord, p1, p2, total, at);
    leg(fragCoord, p2, b, total, at);
    float off = at.x, s = at.y;

    // The pulse eases in to the cursor, then the tail follows it home.
    float go = clamp(t / ARRIVE, 0.0, 1.0);
    float front = total * (1.0 - pow(1.0 - go, 3.0));
    float gone = smoothstep(ARRIVE, 1.0, t);
    float back = total * gone * gone;
    float live = (1.0 - smoothstep(front - 1.0, front + 1.0, s)) * smoothstep(back - 1.0, back + 0.25 * h, s);
    float fade = 1.0 - smoothstep(0.5, 1.0, t);

    float w = max(0.75, h / 26.0);
    float gap = SPACING * h, ring = 0.13 * h;
    float track = stroke(off, w) * live;

    // Side tracks: one hugs the start, one the end, each between two vias.
    float left = off > 0.0 ? 0.10 : 0.34;
    vec2 ends = total * vec2(left, left + 0.56);
    float lane = abs(off) - gap;
    float vias = min(length(vec2(s - ends.x, lane)), length(vec2(s - ends.y, lane)));
    float inside = step(ends.x, s) * step(s, ends.y) * step(ring, vias);
    float copper = max(stroke(lane, 0.8 * w) * inside, stroke(vias - ring, 0.8 * w));
    copper *= live * smoothstep(5.0 * h, 9.0 * h, total);

    // Where it started: a pad that opens as the pulse leaves.
    float pad = stroke(length(fragCoord - a) - ring * (1.0 + 1.6 * go), w) * (1.0 - gone);

    // Light travelling along the track.
    float behind = max(front - s, 0.0);
    float pulse = exp(-behind / (1.6 * h)) * live * (1.0 - smoothstep(ARRIVE, ARRIVE + 0.25, t));
    // Its glow is round at the front, so it reads as a spark and not a cut end.
    float ahead = max(s - front, 0.0);
    float halo = exp(-(off * off + ahead * ahead) / (0.05 * h * h)) * exp(-behind / (1.2 * h));
    halo *= 1.0 - smoothstep(ARRIVE, ARRIVE + 0.25, t);

    vec3 green = vivid(lin(iPalette[10]));
    vec3 hot = mix(lin(iCurrentCursorColor.rgb), spark(), 0.45);
    float amt = max(max(0.80 * track, 0.50 * copper), 0.7 * pad) * fade;
    float lit = max(track * pulse, 0.6 * copper * pulse);
    amt = max(amt, max(lit, 0.38 * halo));
    vec3 color = mix(green, hot, clamp(1.3 * max(pulse, halo), 0.0, 1.0));

    // Leave the cursor itself alone.
    vec2 q = abs(fragCoord - b) - 0.5 * cur.zw;
    amt *= smoothstep(0.0, 1.5, max(q.x, q.y));

    amt *= STRENGTH * mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
