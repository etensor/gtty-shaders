// cursor_lambda: the cursor writes in fine print.
//
// A jump draws one thread of light, with a few small symbols set above it, and is gone in
// under half a second. Typing underlines the last few letters, barely. At rest the cursor
// carries a single exponent, which now and then becomes another symbol.
//
// The symbols are Latin Modern Math, the typeface of LaTeX, stored as tiny distance fields.

const float STRENGTH = 0.90; // 0 is off, 1 is loud
const float RESTING  = 0.85; // the exponent while you are not typing, 0 for none
const float REST     = 0.7;  // seconds of quiet before it appears
const float SIZE     = 0.62; // of a symbol, in cursor heights
const float SPACING  = 2.6;  // between symbols along a jump, in cursor heights

// The colour. Any vec3 works: green (0.30, 1.00, 0.50), blue (0.35, 0.65, 1.00), purple
// (0.72, 0.45, 1.00), white (0.95, 0.97, 1.00), or iCurrentCursorColor.rgb to follow the cursor.
#define ACCENT vec3(1.00, 0.86, 0.22) // yellow

const float WRITE = 0.10; // seconds for the thread to reach the cursor
const float LAST  = 0.45; // when everything is over
const float EACH  = 4.0;  // seconds an exponent stays before it changes

// Ghostty's y axis points up on Linux and down on macOS. It draws the same triangle
// on both, but Metal and OpenGL disagree on which side is the front, which tells them apart.
#define Y_DOWN gl_FrontFacing

// lambda sum integral partial / nabla pi phi Omega / infinity root forall in / alpha beta psi mapsto
// 16 by 16 samples each, four bits a sample, two words a row.
const uint SYMBOLS[512] = uint[512](
    0x34410000u, 0x00000000u, 0x78720000u, 0x00000004u, 0xA6310000u, 0x00000026u, 0x95000000u, 0x00000038u,
    0x83000000u, 0x00000159u, 0x62000000u, 0x0000027Au, 0x40000000u, 0x00000489u, 0x30000000u, 0x000015A7u,
    0x40000000u, 0x000037A7u, 0x74000000u, 0x00004998u, 0x87400000u, 0x00016A74u, 0x59740000u, 0x00037A51u,
    0x26974000u, 0x00049840u, 0x036A7300u, 0x0026A720u, 0x00378400u, 0x00488500u, 0x00033100u, 0x00133100u,
    0x44444441u, 0x00344444u, 0x99999972u, 0x02699999u, 0x44448951u, 0x03886544u, 0x0037A620u, 0x15842000u,
    0x026A7300u, 0x26510000u, 0x15984000u, 0x02200000u, 0x48951000u, 0x00000000u, 0x7A620000u, 0x00000003u,
    0x68400000u, 0x00000002u, 0x37730000u, 0x00000000u, 0x04863000u, 0x03300000u, 0x01585200u, 0x26620000u,
    0x11258510u, 0x05853111u, 0x55556840u, 0x03897665u, 0x88888872u, 0x02688888u, 0x44444430u, 0x00344444u,
    0x00000000u, 0x00002442u, 0x10000000u, 0x00015885u, 0x30000000u, 0x00026868u, 0x50000000u, 0x00003459u,
    0x51000000u, 0x00000049u, 0x61000000u, 0x00000049u, 0x62000000u, 0x00000048u, 0x72000000u, 0x00000038u,
    0x73000000u, 0x00000038u, 0x83000000u, 0x00000027u, 0x83000000u, 0x00000026u, 0x94000000u, 0x00000016u,
    0x94440000u, 0x00000005u, 0x85872000u, 0x00000004u, 0x58851000u, 0x00000002u, 0x23320000u, 0x00000000u,
    0x44310000u, 0x00000013u, 0x89741000u, 0x00000257u, 0x44673000u, 0x00002696u, 0x04894000u, 0x00015962u,
    0x14884000u, 0x00037940u, 0x55441000u, 0x00059735u, 0x79740000u, 0x0016A777u, 0x25973000u, 0x0026B763u,
    0x03795100u, 0x0026B830u, 0x026B6200u, 0x0016B720u, 0x026B6200u, 0x0015A720u, 0x027A6100u, 0x00049830u,
    0x03884000u, 0x00037951u, 0x57952000u, 0x00015875u, 0x87520000u, 0x00001578u, 0x43100000u, 0x00000124u,
    0x33333331u, 0x13333333u, 0x88888884u, 0x48888888u, 0x99999B72u, 0x26999999u, 0x44459940u, 0x04954444u,
    0x0037B720u, 0x02673000u, 0x01599400u, 0x00495100u, 0x037B7200u, 0x00267300u, 0x15994000u, 0x00049510u,
    0x37B72000u, 0x00027730u, 0x59940000u, 0x00004951u, 0x7B720000u, 0x00002773u, 0x99500000u, 0x00000495u,
    0xB7200000u, 0x00000277u, 0x95000000u, 0x00000049u, 0x62000000u, 0x00000026u, 0x20000000u, 0x00000002u,
    0x00000000u, 0x00000000u, 0x33321000u, 0x02333333u, 0x77775200u, 0x37777777u, 0xAAAA9620u, 0x38AAAAAAu,
    0x58557951u, 0x14555865u, 0x49513773u, 0x00002772u, 0x38620463u, 0x00002683u, 0x27840010u, 0x00001694u,
    0x15A51000u, 0x000016A5u, 0x14973000u, 0x000026A5u, 0x13895000u, 0x000037A5u, 0x026B7200u, 0x000049A5u,
    0x00599400u, 0x00015A94u, 0x00367300u, 0x00004763u, 0x00022000u, 0x00000220u, 0x00000000u, 0x00000000u,
    0x00131000u, 0x00134320u, 0x00375100u, 0x01479863u, 0x20268400u, 0x03797896u, 0x40037610u, 0x04963369u,
    0x72016730u, 0x04940036u, 0x84004840u, 0x03851004u, 0x76104940u, 0x02673002u, 0x67336830u, 0x00487411u,
    0x59579620u, 0x00158864u, 0x9AA96300u, 0x000147A9u, 0x78753000u, 0x00001356u, 0x27840000u, 0x00000012u,
    0x26A51000u, 0x00000000u, 0x15A72000u, 0x00000000u, 0x04872000u, 0x00000000u, 0x01330000u, 0x00000000u,
    0x43200000u, 0x00000234u, 0x98652000u, 0x00024689u, 0x45896200u, 0x00269854u, 0x01599510u, 0x01599510u,
    0x0027B730u, 0x037C7300u, 0x0016B940u, 0x049B6100u, 0x0016B940u, 0x049B6100u, 0x0027B830u, 0x038B7200u,
    0x0038A620u, 0x026A8300u, 0x00598400u, 0x00489500u, 0x02695220u, 0x02259620u, 0x03873750u, 0x05737830u,
    0x05944840u, 0x04844950u, 0x15888840u, 0x03888851u, 0x16888730u, 0x02788861u, 0x03444410u, 0x01444430u,
    0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00122100u, 0x00122200u,
    0x14677520u, 0x02577641u, 0x58977951u, 0x15866784u, 0x89632673u, 0x27521377u, 0xA6300484u, 0x38400048u,
    0x84000484u, 0x3840026Au, 0x77412573u, 0x27633698u, 0x47866851u, 0x15877985u, 0x13677520u, 0x02567641u,
    0x00122100u, 0x00022100u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u,
    0x00000000u, 0x00330000u, 0x00000000u, 0x01673000u, 0x00000000u, 0x00495000u, 0x00000000u, 0x00277200u,
    0x00000000u, 0x00059400u, 0x00000000u, 0x00027720u, 0x00010000u, 0x00005940u, 0x00364100u, 0x00003762u,
    0x00598510u, 0x00001584u, 0x22795610u, 0x00000376u, 0x44873100u, 0x00000158u, 0x66951000u, 0x00000037u,
    0x88730000u, 0x00000015u, 0x7A510000u, 0x00000003u, 0x58400000u, 0x00000001u, 0x24100000u, 0x00000000u,
    0x00003410u, 0x01430000u, 0x00016840u, 0x03862000u, 0x00037730u, 0x02783000u, 0x00159510u, 0x01595100u,
    0x00278300u, 0x00377300u, 0x55596100u, 0x00169555u, 0x99984000u, 0x00048999u, 0x55872000u, 0x00026855u,
    0x15950000u, 0x00004951u, 0x37730000u, 0x00003773u, 0x59510000u, 0x00001595u, 0x68400000u, 0x00000387u,
    0x86200000u, 0x00000268u, 0x94000000u, 0x00000049u, 0x73000000u, 0x00000027u, 0x30000000u, 0x00000003u,
    0x32000000u, 0x02444444u, 0x87520000u, 0x04899999u, 0x78963000u, 0x03666666u, 0x247A6200u, 0x00111111u,
    0x00379510u, 0x00000000u, 0x00048720u, 0x00000000u, 0x33337840u, 0x01333333u, 0x77777940u, 0x04777777u,
    0x77777940u, 0x04777777u, 0x22227840u, 0x01222222u, 0x00048720u, 0x00000000u, 0x00379500u, 0x00000000u,
    0x34796200u, 0x00111112u, 0x79963000u, 0x03666666u, 0x86420000u, 0x04888888u, 0x32000000u, 0x01444444u,
    0x00000000u, 0x00000000u, 0x22100000u, 0x00000012u, 0x76530000u, 0x01100357u, 0x67974100u, 0x36403796u,
    0x13698400u, 0x38615A73u, 0x0037B730u, 0x26737A61u, 0x00059A51u, 0x04958A50u, 0x00038C73u, 0x03778A50u,
    0x00026B84u, 0x00488A50u, 0x00016A94u, 0x00269A50u, 0x00015A83u, 0x03348A52u, 0x42126A62u, 0x27649996u,
    0x87669740u, 0x1596A757u, 0x56775300u, 0x02576413u, 0x02221000u, 0x00122000u, 0x00000000u, 0x00000000u,
    0x00000000u, 0x00002443u, 0x41000000u, 0x00036887u, 0x73000000u, 0x00059546u, 0x76100000u, 0x00159503u,
    0x58300000u, 0x00048633u, 0x78400000u, 0x00025888u, 0x57610000u, 0x00015966u, 0x15720000u, 0x00027831u,
    0x04830000u, 0x00027830u, 0x03840000u, 0x00016951u, 0x24861000u, 0x00004774u, 0x78672000u, 0x00001478u,
    0x54483000u, 0x00000024u, 0x00384000u, 0x00000000u, 0x00275100u, 0x00000000u, 0x00033000u, 0x00000000u,
    0x00000000u, 0x00000330u, 0x00000000u, 0x00002661u, 0x00000000u, 0x00001572u, 0x00000000u, 0x00000484u,
    0x14541000u, 0x00145375u, 0x37784000u, 0x00279566u, 0x38766200u, 0x00377457u, 0x47947300u, 0x00266148u,
    0x55963000u, 0x00157337u, 0x64962000u, 0x00037526u, 0x75961000u, 0x00014865u, 0x88630000u, 0x00001478u,
    0x75200000u, 0x00000034u, 0x66100000u, 0x00000002u, 0x57200000u, 0x00000001u, 0x23100000u, 0x00000000u,
    0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000010u, 0x00000000u, 0x00000353u, 0x00025400u,
    0x00000594u, 0x00038610u, 0x00000594u, 0x00159400u, 0x22222594u, 0x02586222u, 0x77777794u, 0x36877777u,
    0x66666694u, 0x36866666u, 0x22222594u, 0x02586222u, 0x00000594u, 0x00159400u, 0x00000594u, 0x00038610u,
    0x00000353u, 0x00025400u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u, 0x00000000u);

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

float stroke(float d, float w) { return 1.0 - smoothstep(w - 0.5, w + 0.7, abs(d)); }

float ink(int which, ivec2 at) {
    at = clamp(at, 0, 15);
    uint word = SYMBOLS[which * 32 + at.y * 2 + (at.x >> 3)];
    return float((word >> uint(4 * (at.x & 7))) & 15u) / 15.0;
}

// Coverage of a symbol; q is the offset from its centre in pixels, y downwards.
float symbol(int which, vec2 q, float size) {
    vec2 uv = (q / size + 0.5) * 16.0 - 0.5;
    if (min(uv.x, uv.y) < -0.5 || max(uv.x, uv.y) > 15.5) return 0.0;
    ivec2 i = ivec2(floor(uv));
    vec2 f = fract(uv);
    float s = mix(mix(ink(which, i), ink(which, i + ivec2(1, 0)), f.x),
                  mix(ink(which, i + ivec2(0, 1)), ink(which, i + ivec2(1, 1)), f.x), f.y);
    // The field spans 1.6 samples each way. Hairlines get a touch of extra weight.
    return clamp((s - 0.5) * 3.2 * size / 16.0 + 0.62 + 0.012 * size, 0.0, 1.0);
}

// How empty the ground under a symbol is, so it steps aside for text as one piece.
float vacant(vec2 at, float size) {
    float least = 1.0;
    for (int i = 0; i < 9; i++) {
        vec2 o = vec2(float(i % 3), float(i / 3)) * 0.5 - 0.5;
        least = min(least, paper(texture(iChannel0, (at + o * size * 0.8) / iResolution.xy)));
    }
    return least;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 base = texture(iChannel0, fragCoord / iResolution.xy);
    fragColor = base;
    float since = iTime - iTimeCursorChange;
    if (since < 0.0 || iFocus == 0 || iCursorVisible == 0) return;

    vec4 cur = iCurrentCursor, old = iPreviousCursor;
    float h = max(cur.w, 1.8 * cur.z), size = SIZE * h, w = max(0.5, h / 44.0);
    vec2 a = old.xy + vec2(0.5, -0.5) * old.zw;
    vec2 b = cur.xy + vec2(0.5, -0.5) * cur.zw;
    vec2 ab = b - a, p = fragCoord - b;
    vec2 flip = vec2(1.0, Y_DOWN ? 1.0 : -1.0); // to y downwards
    float trip = length(ab), amt = 0.0, hot = 0.0;

    if (since < LAST && trip > 1.6 * h) {
        vec2 dir = ab / trip, nrm = vec2(-dir.y, dir.x);
        // The side of the thread that is up on the screen, or left of a vertical one.
        if (nrm.y * flip.y > 0.01 || (abs(nrm.y) <= 0.01 && nrm.x > 0.0)) nrm = -nrm;
        float s = dot(fragCoord - a, dir), off = dot(fragCoord - a, nrm);
        if (s > -size && s < trip + size && abs(off) < 1.6 * h) {
            float go = clamp(since / WRITE, 0.0, 1.0), gone = clamp((since - 0.05) / (LAST - 0.05), 0.0, 1.0);
            float front = trip * (1.0 - (1.0 - go) * (1.0 - go));
            float back = trip * gone * gone * (3.0 - 2.0 * gone);
            // Brightest at the cursor, nothing at the far end.
            float along = clamp((s - back) / max(trip - back, 1.0), 0.0, 1.0) * step(s, front);
            float fade = 1.0 - gone * gone;
            float thread = stroke(off, w) + 0.22 * exp(-abs(off) / (0.09 * h));
            amt = thread * along * along * fade * mix(0.3, 1.0, paper(base));
            hot = 0.6 * stroke(off, w) * along * along * along * fade;

            float each = SPACING * h;
            float i = floor(s / each);
            float t = (i + 0.5) * each;
            if (i >= 0.0 && t < trip - 0.9 * h) {
                // Lit as the thread goes by, then dimmed in the same order.
                float reached = WRITE * (1.0 - sqrt(1.0 - t / trip));
                float age = since - reached;
                vec2 at = a + dir * t + nrm * (0.48 + 0.10 * smoothstep(0.0, 0.3, age)) * h;
                vec2 q = (fragCoord - at) * flip;
                if (age > 0.0 && max(abs(q.x), abs(q.y)) < 0.5 * size) {
                    int which = int(hash(vec2(i * 7.7, fract(iTimeCursorChange * 3.17) * 97.0)) * 15.99);
                    float on = symbol(which, q, size) * smoothstep(0.0, 0.05, age);
                    on *= 1.0 - smoothstep(0.08, 0.34, age);
                    amt = max(amt, 0.85 * on * vacant(at, size));
                }
            }
        }
    } else if (since < LAST && trip > 0.1 * h && trip <= 1.6 * h && abs(ab.y) < 0.1 * h) {
        // A line under what was just typed, fading towards the start of the word.
        float under = (p.y * flip.y - 0.5 * cur.w) + 0.5;
        float s = -p.x * sign(ab.x) / (3.2 * h);
        float k = 1.0 - since / LAST;
        if (s > 0.0 && s < 1.0) amt = 0.6 * stroke(under, w) * (1.0 - s) * (1.0 - s) * k * k;
    }

    // The exponent, at the cursor's shoulder.
    float rest = RESTING * smoothstep(REST, REST + 0.9, since);
    vec2 at = b + vec2(0.5 * cur.z + 0.42 * h, -flip.y * 0.36 * cur.w);
    vec2 q = (fragCoord - at) * flip;
    if (rest > 0.0 && max(abs(q.x), abs(q.y)) < 1.1 * size) {
        // It always starts as a lambda.
        float turn = (since - REST) / EACH, u = fract(turn);
        float n = floor(turn);
        int which = n < 0.5 ? 0 : int(hash(vec2(n, 3.0)) * 15.99);
        float show = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u));
        if (n < 0.5) show = 1.0 - smoothstep(0.88, 1.0, u);
        // Each one settles into place from slightly above.
        q.y += 0.10 * size * (1.0 - smoothstep(0.0, 0.2, u)) * step(0.5, n);
        float on = symbol(which, q, size) + 0.05 * exp(-dot(q, q) / (0.10 * size * size));
        amt = max(amt, on * show * rest * vacant(at, size));
    }
    if (amt <= 0.003) return;

    // Leave the cursor itself alone.
    vec2 c = abs(p) - 0.5 * cur.zw;
    amt *= smoothstep(-0.5, 1.0, max(c.x, c.y));

    vec3 color = lin(ACCENT) * mix(1.0, 0.45, light());
    color = mix(color, spark(), clamp(hot, 0.0, 0.8));
    fragColor = mix(base, vec4(color, 1.0), clamp(amt * STRENGTH, 0.0, 1.0));
}
