// Soliton · steady electron paths, with playback lighting the wake.
void mainImage(out vec4 color, in vec2 pixel) {
    color = texture(iChannel0, pixel/iResolution.xy);
    if (iFocus == 0) return;
    float h = max(14.0, iCurrentCursor.w);
    vec2 center = iCurrentCursor.xy + .5*vec2(iCurrentCursor.z,-h);
    vec2 p = (pixel-center)/h;
    float r = length(p);
    if (r > 4.6 || r < .26) return;
    float paper = 1.0-smoothstep(.103,.116,max(color.r,max(color.g,color.b)));
    if (paper == 0.0) return;

    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b-173.0/255.0) < .003 && ctl.g < .003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);
    float age = max(0.0,iTime-iTimeCursorChange);
    float typing = exp(-2.0*age);
    vec3 ice = vec3(.22,.72,.94);
    vec3 gold = vec3(1.0,.65,.30);

    // Precession and orbital phase depend only on elapsed time. The cloud
    // breathes with the bass without displacing the orbit or the particle.
    float spin = .092*iTime;
    vec2 axis = vec2(cos(spin),sin(spin));
    float lobe = dot(p,axis);
    float density = lobe*lobe*exp(-.55*r*r);
    vec3 light = mix(ice,gold,smoothstep(-1.5,1.5,lobe))
               * density*(.073+.10*band.r+.046*typing);

    for (int i=0; i<3; ++i) {
        float k = float(i);
        float angle = spin + 1.04719755*k;
        vec2 a = vec2(cos(angle),sin(angle));
        float tilt = .42 + .085*cos(1.6*spin+2.0944*k);
        vec2 q = vec2(dot(p,a), dot(p,vec2(-a.y,a.x)));
        vec2 plane = vec2(q.x,q.y/tilt);
        float radius = 2.52+.21*k;
        float d = abs(length(plane)-radius);
        float line = .055*exp(-14.0*d) + .014*exp(-3.2*d);

        // Offset the brightest part of each trail behind its leading tip.
        float theta = iTime*(.44+.05*k) + 2.0944*k;
        vec2 dir = vec2(cos(theta),sin(theta));
        vec2 offset = q - radius*vec2(dir.x,dir.y*tilt);
        float d2 = dot(offset,offset);
        vec2 behind = vec2(dir.y,-dir.x);
        vec2 unit = plane/length(plane);
        float tail = smoothstep(.5,1.0,dot(unit,dir))
                   * smoothstep(-.025,.23,dot(unit,behind));
        vec3 tint = i == 0 ? ice : (i == 1 ? gold : vec3(.53,.86,.74));
        float halo = (.22+.16*band.r+.09*typing)*exp(-11.0*d2);
        light += tint*(line*(1.0+tail*(2.2+2.0*band.g))+halo);
        light += mix(tint,vec3(1.0),.75)*(.49+.21*band.b)*exp(-105.0*d2);
    }
    color.rgb += min(light,vec3(.86))*paper*color.a*smoothstep(.30,.64,r);
}
