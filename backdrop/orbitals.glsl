// orbitals: one hydrogen atom, and you are the light source.
//
// A cross-section of real solutions to the Schrodinger equation,
//
//     psi(r, t) = R_nl(r) P_l(cos theta) e^(-i E_n t),   E_n = -1 / 2n^2
//
// The atom climbs and falls through 2p 3d 4f 5d 4p 3s, a loop in which every
// step changes l by exactly one, the only jumps light can drive. Midway through
// a jump it is in two states at once and the cloud sloshes at their energy
// difference. Colour is the phase of psi. The grain is the Born rule: a speck
// lands with probability |psi|^2.
//
// Each keystroke emits a photon from the cursor in a Balmer-line colour, and the
// cloud flares as the wavefront passes the nucleus.
//
// ghostfx: screen

const float STRENGTH = 0.50; // 0 is off, 1 is loud
const float DWELL    = 14.0; // seconds per transition
const float SLOSH    = 14.0; // how fast the cloud sloshes mid-jump
const float GRAIN    = 0.55; // brightness of the measurement specks
const float PHOTON   = 0.32; // brightness of the keystroke wavefront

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

float hash(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

// (n, l, display gain, radius in Bohr radii holding 95% of the electron).
// The gain levels the outermost lobes so no state is dimmer than its neighbour.
vec4 state(int i) {
    if (i == 0) return vec4(2.0, 1.0, 1.3591, 9.15);
    if (i == 1) return vec4(3.0, 2.0, 0.4618, 17.76);
    if (i == 2) return vec4(4.0, 3.0, 0.0930, 28.87);
    if (i == 3) return vec4(5.0, 2.0, 0.2655, 52.33);
    if (i == 4) return vec4(4.0, 1.0, 1.4316, 35.44);
    return vec4(3.0, 0.0, 4.9223, 21.39);
}

float psi(vec4 q, float r, float c) {
    float n = q.x, l = q.y;
    float x = 2.0 * r / n;
    float k = n - l - 1.0, a = 2.0 * l + 1.0;
    // Associated Laguerre polynomial; k is only ever 0 or 2 in this loop.
    float L = k < 0.5 ? 1.0 : 0.5 * x * x - (a + 2.0) * x + 0.5 * (a + 1.0) * (a + 2.0);
    // Legendre polynomial.
    float P = l < 0.5 ? 1.0
            : l < 1.5 ? c
            : l < 2.5 ? 1.5 * c * c - 0.5
                      : (2.5 * c * c - 1.5) * c;
    float xl = l < 0.5 ? 1.0 : l < 1.5 ? x : l < 2.5 ? x * x : x * x * x;
    return q.z * xl * exp(-0.5 * x) * L * P;
}

// Hydrogen's visible series, roughly as the eye sees it: 656, 486, 434, 410 nm.
vec3 balmer(float i) {
    if (i < 0.5) return vec3(1.0, 0.07, 0.05);
    if (i < 1.5) return vec3(0.05, 0.65, 1.0);
    if (i < 2.5) return vec3(0.16, 0.10, 1.0);
    return vec3(0.36, 0.05, 0.85);
}

// Dark gradients band at eight bits, so nudge each pixel by under one level.
vec3 dither(vec3 c, vec2 at) {
    float n = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))) - 0.5;
    return max(c + n / 255.0 * 1.6 * sqrt(max(c, 0.0)), 0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 res = iResolution.xy;
    vec4 base = texture(iChannel0, fragCoord / res);
    fragColor = base;
    float blank = paper(base);
    if (blank <= 0.0) return;
    blank *= quiet(fragCoord);

    // Where we are in the loop, and how far through the current jump.
    float beat = iTime / DWELL;
    int i = int(mod(floor(beat), 6.0));
    vec4 A = state(i), B = state(i < 5 ? i + 1 : 0);
    float mixing = 1.5708 * smoothstep(0.35, 0.95, fract(beat));
    float ca = cos(mixing), sb = sin(mixing);

    vec2 nucleus = 0.5 * res;
    vec2 p = (fragCoord - nucleus) / (0.47 * res.y);
    float tilt = iTime * 0.05;
    p = mat2(cos(tilt), -sin(tilt), sin(tilt), cos(tilt)) * p;
    // The camera pulls back as the atom swells.
    float r = max(length(p) * mix(A.w, B.w, sb * sb), 1e-4);
    float c = p.y / max(length(p), 1e-4);

    float omega = 0.5 / (A.x * A.x) - 0.5 / (B.x * B.x);
    // Compressed with a square root, because the real frequencies span a factor of
    // six and both ends should stay watchable. A whole number of cycles per jump
    // means the phase lands where the next one starts.
    float cycles = floor(1.5 + SLOSH * sqrt(abs(omega)));
    float phase = 6.2831853 * cycles * fract(beat);
    float a = ca * psi(A, r, c), b = sb * psi(B, r, c);
    vec2 amp = vec2(a + b * cos(phase), b * sin(phase));
    float density = dot(amp, amp);
    float glow = density / (density + 0.45);

    // The wavefront: an oscillation under a Gaussian envelope, dying as it spreads.
    float h = max(iCurrentCursor.w, 12.0);
    vec2 source = iCurrentCursor.xy + vec2(0.5 * iCurrentCursor.z, -0.5 * iCurrentCursor.w);
    float since = max(iTime - iTimeCursorChange, 0.0);
    float front = since * 1.1 * res.y;
    float behind = (front - length(fragCoord - source)) / h;
    float packet = exp(-0.35 * behind * behind) * (0.6 + 0.4 * cos(behind * 5.0));
    packet *= exp(-3.2 * since);
    float column = floor(iCurrentCursor.x / max(0.5 * h, 1.0));
    vec3 light = balmer(mod(column, 4.0));
    float hit = exp(-pow((front - length(source - nucleus)) / (0.22 * res.y), 2.0));
    hit *= exp(-1.5 * since);

    vec3 plus = lin(iPalette[6]), minus = lin(iPalette[5]);
    vec3 ink = mix(minus, plus, 0.5 + 0.5 * amp.x / sqrt(density + 1e-6));

    // Contours of equal probability, a factor of four apart.
    float level = 0.5 * log2(density + 1e-6);
    float contour = abs(fract(level) - 0.5) / max(fwidth(level), 1e-4);
    contour = (1.0 - smoothstep(0.4, 1.4, contour)) * smoothstep(0.004, 0.05, density);

    // Specks: every cell re-rolls on its own clock and fades until the next roll.
    float cell = max(2.0, floor(res.y / 500.0));
    vec2 id = floor(fragCoord / cell);
    float clock = iTime * 1.6 + hash(vec3(id, 7.0));
    float roll = hash(vec3(id, mod(floor(clock), 251.0)));
    float speck = step(roll, 0.16 * glow) * sin(3.1416 * fract(clock));

    float amt = (0.42 + 0.5 * hit) * glow + 0.22 * contour + GRAIN * speck;
    amt = clamp(amt * STRENGTH, 0.0, 1.0);
    float ray = clamp(packet * PHOTON, 0.0, 1.0);
    ink = mix(ink, light, max(ray / max(ray + amt, 1e-4), 0.6 * hit));
    amt = max(amt, ray) * blank;
    fragColor = mix(base, vec4(ink, 1.0), amt);
    fragColor.rgb = dither(fragColor.rgb, fragCoord);
}
