// Acid · slow liquid contours. One terminal sample, two domain warps.
void mainImage(out vec4 color, in vec2 pixel) {
    vec2 uv = pixel/iResolution.xy;
    color = texture(iChannel0,uv);
    float paper = 1.0-smoothstep(.103,.116,max(color.r,max(color.g,color.b)));
    if (paper <= 0.0) return;
    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b - 173.0/255.0) < .003 && ctl.g < .003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);
    float t = .16*iTime;
    vec2 p = (pixel-.5*iResolution.xy)/iResolution.y;
    p *= 3.1;
    p += .56*sin(p.yx*1.65+vec2(t,-t));
    p += .26*cos(p.yx*2.64+vec2(-1.37*t,t));
    float field = sin(p.x+t)+cos(1.27*p.y-t)+.48*sin(1.68*(p.x+p.y)-t);
    float contour = .5+.5*cos(8.0*field+t);
    float vein = contour*contour;
    vein *= vein;
    vein *= vein;
    vec3 hue = .52+.48*cos(vec3(.1,2.15,4.25)+field*2.1+t+.34*band.b);
    float envelope = .48+.52*smoothstep(.03,.62,length(uv-.5));
    float energy = .065+.027*band.r+(.075+.032*band.g)*vein;
    color.rgb += hue*energy*paper*color.a*envelope;
}
