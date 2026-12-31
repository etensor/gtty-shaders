// Fibonacci · golden-angle stars. Two consecutive Fibonacci numbers give
// a local basis for the spiral, so even the outer edge costs four probes.
vec2 nearestStar(float radius, float turns) {
    const float phi = 1.618034;
    const float alpha = .38196601;
    float k = max(3.0, floor(log(max(1.0,5.3*radius))/log(phi)));
    vec2 stepN = floor(pow(vec2(phi),vec2(k,k+1.0))*.4472136 + .5);
    vec2 stepT = fract(stepN*alpha+.5)-.5;
    mat2 basis = mat2(stepN.x,stepT.x,stepN.y,stepT.y);
    vec2 cell = floor(inverse(basis)*vec2(radius*radius,turns));
    vec2 best = vec2(10.0,0.0);
    for (int i=0; i<4; ++i) {
        vec2 coord = basis*(cell+vec2(i%2,i/2));
        float radial = sqrt(max(0.0,coord.x))-radius;
        float arc = 6.2831853*radius*(coord.y-turns);
        float dist = radial*radial + arc*arc;
        if (dist < best.x) best = vec2(dist,coord.x);
    }
    return best;
}

void mainImage(out vec4 color, in vec2 pixel) {
    color = texture(iChannel0,pixel/iResolution.xy);
    float paper = 1.0-smoothstep(.103,.116,max(color.r,max(color.g,color.b)));
    if (paper == 0.0) return;

    // A single co-rotating coordinate system for the stars and their arms.
    // Limit the tangential speed on large displays to about 10 px/s.
    vec2 p = pixel-.5*iResolution.xy;
    float span = length(iResolution.xy)*.5;
    float r = length(p);
    if (r < .5) return;
    float speed = min(.021,10.0/span);
    float angle = atan(p.y,p.x)-speed*iTime;
    float pitch = clamp(min(iResolution.x,iResolution.y)*.022,8.0,22.0);
    vec2 seed = nearestStar(r/pitch,fract(angle/6.2831853));

    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b-173.0/255.0) < .003 && ctl.g < .003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);

    // A logarithmic sweep picks out groups of golden-angle seeds. Each
    // seed keeps its own color and responds to just one part of the mix.
    float u = r/span;
    float sweep = 5.0*angle + 10.0*log(1.0+4.0*u);
    float arm = smoothstep(-.72,.98,cos(sweep));
    float group = fract(seed.y*.754877666);
    vec3 tint = vec3(.32,.60,.83);
    float level = band.r;
    if (group > .42) {
        tint = vec3(.48,.80,.67);
        level = band.g;
    }
    if (group > .82) {
        tint = vec3(1.0,.70,.37);
        level = band.b;
    }
    float star = exp(-seed.x*67.0) + .16*exp(-seed.x*10.0);
    float halo = .012*arm*arm*(1.0+.65*band.r);
    float fade = smoothstep(0.0,.07,u)*(1.0-smoothstep(.68,1.06,u));
    float power = (.045+.117*arm)*(1.0+.67*level);
    color.rgb += (tint*star*power + vec3(.37,.64,.79)*halo)*fade*paper*color.a;
}
