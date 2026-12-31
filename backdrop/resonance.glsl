// Resonance · a bank of coupled oscillators along the bottom of the pane.
// Playback swells the ribbon while the wave phase advances steadily.
// Ghostty's y axis points up on Linux and down on macOS. It draws the same triangle
// on both, but Metal and OpenGL disagree on which side is the front, which tells them apart.
#define Y_DOWN gl_FrontFacing

void mainImage(out vec4 color, in vec2 pixel) {
    vec2 uv = pixel / iResolution.xy;
    color = texture(iChannel0, uv);
    if (Y_DOWN) uv.y = 1.0-uv.y;
    if (uv.y > .29) return;
    vec3 control = iPalette[254].rgb;
    bool live = abs(control.b - 173.0/255.0) < .003 && control.g < .003;
    vec3 bands = live ? iPalette[255].rgb : vec3(.08,.07,.04);
    float phase = iTime*.32;
    float x = uv.x*6.2831853;
    float amp = .023 + .017*bands.r;
    vec3 light = vec3(0.0);
    for (int i=0; i<7; ++i) {
        float k = float(i)/6.0;
        float wave = sin(x + phase + k*1.4) * cos(2.0*x-phase+k);
        float harmonic = sin(4.0*x + phase - k*2.3);
        float y = .032 + amp*(1.0 + wave) + k*.019 + (.006+.003*bands.g)*harmonic;
        float d = abs(uv.y-y)*iResolution.y;
        vec3 palette = .53 + .47*cos(vec3(0.0,2.1,4.2) + k*2.7 + .42*bands.b + .28*sin(phase));
        float core = exp(-d*d*.26);
        float glow = exp(-.10*d);
        light += palette * (.14*core + .030*glow) * (.48+.42*bands.r+.14*bands.g);
    }
    float ink = 1.0-smoothstep(.16,.34,max(color.r,max(color.g,color.b)));
    color.rgb += (1.0-color.rgb) * min(light,vec3(.65)) * color.a * ink;
}
