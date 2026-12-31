// Flux · rotating dipole. The real and imaginary parts of log((z+a)/(z-a))
// carry pulses and field lines in perpendicular directions.
void mainImage(out vec4 color, in vec2 pixel) {
    color = texture(iChannel0,pixel/iResolution.xy);
    if (iFocus == 0) return;
    float h = max(14.0,iCurrentCursor.w);
    vec2 p = (pixel-iCurrentCursor.xy-.5*vec2(iCurrentCursor.z,-h))/h;
    float r = length(p);
    if (r > 10.0 || r < .25) return;
    vec3 ctl = iPalette[254].rgb;
    bool live = abs(ctl.b - 173.0/255.0) < .003 && ctl.g < .003;
    vec3 band = live ? iPalette[255].rgb : vec3(0.0);
    float phase = live ? ctl.r*6.2831853 : 0.0;
    float age = max(0.0,iTime-iTimeCursorChange);
    float kick = exp(-1.38*age);
    float travel = length(iCurrentCursor.xy-iPreviousCursor.xy)/h;
    float wake = exp(-.45*(r-5.0*age)*(r-5.0*age));

    // Pull the poles together on input. Rotate the outer lines a little
    // behind the poles to give the travelling impulse a twist.
    float theta = .38*iTime + .24*sin(phase+.6*iTime) - .105*r
                + kick*(.27+.07*min(travel,4.0)) + .18*wake;
    vec2 axis = vec2(cos(theta),sin(theta));
    vec2 z = vec2(dot(p,axis),dot(p,vec2(-axis.y,axis.x)));
    float a = 2.42 + .82*band.r - .61*kick + .15*sin(iTime);
    float left = max(.02,length(z+vec2(a,0)));
    float right = max(.02,length(z-vec2(a,0)));
    float potential = log(left/right);
    float stream = atan(2.0*a*z.y,dot(z,z)-a*a+.00001);
    float scale = h*left*right/(2.0*a);
    float line = abs(fract(stream*3.18309886+.5)-.5)*.31415927*scale;
    float thread = .24*exp(-line*line*.78)+.038*exp(-line*.30);
    float beat = .5+.5*cos(5.0*potential - 7.2*iTime - phase*2.0 + 1.4*sin(4.0*stream));
    float spark = pow(beat,12.0);
    vec3 tint = mix(vec3(.60,.31,1.),vec3(.06,.82,.98),smoothstep(-1.38,1.38,potential));
    tint = mix(tint,vec3(1.,.70,.40),.58*band.b*spark);
    float pole = min(left,right);
    float light = thread*(.46+1.48*spark+.7*wake+.7*band.g) + .42*exp(-pole*pole*5.0);
    float fade = (1.0-smoothstep(4.0,10.0,r)) * (.46+.52*kick+.43*band.r);
    float ink = 1.0-smoothstep(.10,.32,length(color.rgb));
    color.rgb += tint*min(.78,light*fade)*color.a*ink*smoothstep(.32,.66,r);
}
