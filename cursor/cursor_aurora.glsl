// cursor_aurora: a thin edge of light around the cursor, drifting through neighbouring colours.
//
// Nothing happens while you type. When you stop, the light gathers along the cursor's outline
// and flows, a little taller where it is brighter, the way an aurora stands on the horizon.
//
// It draws no trail, so it pairs with any shader that does. Put it anywhere in the stack.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float REST     = 0.6;  // seconds of quiet before it starts
const float SPREAD   = 75.0; // degrees of the colour wheel it wanders either way, 0 for one colour
const float SPEED    = 1.0;  // of the drift
const float REACH    = 0.10; // how far the light reaches, in cursor heights
const float ON_TEXT  = 0.25; // how much of it shows on top of text

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00), or iCurrentCursorColor.rgb to follow the cursor.
#define ACCENT vec3(0.25, 1.00, 0.72) // green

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

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;
    float still = iTime - iTimeCursorChange - REST;
    if (still <= 0.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor;
    float h = max(cur.w, 1.8 * cur.z);
    vec2 p = fragCoord - (cur.xy + vec2(0.5, -0.5) * cur.zw);
    vec2 room = 0.5 * cur.zw + 0.13 * h;
    float round_ = 0.15 * h;
    vec2 q = abs(p) - room + round_;
    float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_;
    if (edge > 0.8 * h || max(abs(p.x) - 0.5 * cur.z, abs(p.y) - 0.5 * cur.w) < 0.0) return;

    float angle = atan(p.y / room.y, p.x / room.x), t = SPEED * still;
    // Two slow waves going opposite ways never line up twice the same.
    float flow = 0.5 + 0.25 * sin(angle + 0.9 * t) + 0.25 * sin(2.0 * angle - 0.6 * t + 1.0);
    float hue = 0.6 * sin(angle - 0.5 * t) + 0.4 * sin(2.0 * angle + 0.35 * t);
    float up = (Y_DOWN ? -p.y : p.y) / room.y;

    // Soft outside, crisp on the line, and dark between the line and the cursor.
    float reach = REACH * h * (0.45 + flow) * (1.0 + 0.6 * clamp(up, 0.0, 1.0));
    float veil = 0.55 * flow * exp(-max(edge, 0.0) / reach) * smoothstep(-0.07 * h, 0.0, edge);
    veil *= 1.0 - smoothstep(0.3 * h, 0.8 * h, edge);
    float line = stroke(edge, max(0.55, h / 40.0)) * (0.35 + 0.65 * flow);
    float amt = max(line, veil) * smoothstep(0.0, 1.4, still) * STRENGTH;

    vec3 color = lin(wheel(ACCENT, SPREAD * hue)) * mix(1.0, 0.45, light());
    color = mix(color, spark(), 0.35 * line * flow);
    amt *= mix(ON_TEXT, 1.0, paper(base));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt, 0.0, 1.0));
}
