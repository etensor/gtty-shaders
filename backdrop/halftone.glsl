// Halftone · modulate dot size in the paper instead of quantizing glyphs.
// ghostfx: screen
void mainImage(out vec4 color, in vec2 pixel) {
    color = texture(iChannel0,pixel/iResolution.xy);
    float paper = 1.0-smoothstep(.103,.116,max(color.r,max(color.g,color.b)));
    if (paper <= 0.0) return;
    vec2 grid = mat2(.8,-.6,.6,.8)*pixel/6.0;
    float d = length(fract(grid)-.5);
    float dist = length(pixel-iCurrentCursor.xy)/iResolution.y;
    float age = max(0.0,iTime-iTimeCursorChange);
    float ripple = exp(-1.8*age)*cos(32.0*dist-7.0*age);
    float size = .18+.06*sin(dist*16.0-iTime*.7)+.065*ripple;
    float dotInk = 1.0-smoothstep(size-.08,size+.08,d);
    color.rgb += vec3(.029,.044,.053)*dotInk*paper*color.a;
}
