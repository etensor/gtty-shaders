// Tunnel · rounded rectangular depth isolines in the margins.
// ghostfx: screen
void mainImage(out vec4 color, in vec2 pixel) {
    vec2 uv = pixel/iResolution.xy;
    color = texture(iChannel0,uv);
    float paper = 1.0-smoothstep(.103,.116,max(color.r,max(color.g,color.b)));
    if (paper <= 0.0) return;
    vec2 focus = .5+.11*(iCurrentCursor.xy/iResolution.xy-.5);
    vec2 p = abs(uv-focus)*2.0;
    vec2 q = p*p;
    float r = sqrt(sqrt(dot(q,q)));
    if (r < .14) return;
    float depth = log(r)*5.2-iTime*.37;
    float line = abs(fract(depth+.5)-.5)*r;
    float tracer = .5+.5*cos(7.0*atan(p.y,p.x)+floor(depth+.5)*1.7-iTime);
    float edge = smoothstep(.14,1.04,r);
    vec3 tint = mix(vec3(.26,.58,.90),vec3(.16,.94,.67),tracer);
    float strength = .016 + .072*exp(-line*line*3100.0) + .026*exp(-line*11.0);
    color.rgb += tint*strength*edge*paper*color.a;
}
