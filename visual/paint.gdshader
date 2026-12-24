shader_type canvas_item;
render_mode unshaded;

// All distances in original 1920x1080 pixels. Integer cycle counts close the loop.
uniform float seconds = 8.0;
uniform float strength = 1.0;
uniform vec4 distance_px = vec4(32.0, 25.0, 52.0, 8.5); // river, flame, air, reeds
uniform vec4 cycles = vec4(6., 12., 1., 3.);
uniform sampler2D field : filter_linear, repeat_disable;
uniform bool moving;
uniform bool storm;
uniform float proof_time = -1.0;
varying vec4 tint;

void vertex() {
    tint = COLOR;
}

void fragment() {
    vec4 flow = texture(field, UV);
    float gain = flow.b * strength;
    if (moving && gain > .001) {
        vec2 p = UV / TEXTURE_PIXEL_SIZE;
        float t = fract((proof_time < 0. ? TIME : proof_time) / seconds);
        float a = t * TAU;
        float grain = sin(dot(p,vec2(.019,.011))+a)*cos(p.y*.033-2.*a);
        float curl = sin(p.y*.049 + p.x*.013 + 3.*a + .65*grain);
        vec2 dir = (flow.rg*255.-128.) / 127.;
        float phase = dot(p,vec2(.001,.004)) + .07*grain;
        float swell = sin(dot(p,vec2(.005,.008)) + a + .3*grain);
        vec2 travel = vec2(0.);
        vec2 wobble = vec2(0.);
        vec3 shine = vec3(0.);
        float illumination = 1.;
        vec3 base = texture(TEXTURE,UV).rgb;
        float flicker = sin(7.*a) + .57*sin(12.*a+.9) + .32*sin(19.*a);
        int kind = int(round(texelFetch(field, ivec2(UV*vec2(textureSize(field,0))),0).a*255./40.));
        if (kind == 1) {
            float ripple = sin(p.y*.36 + .8*curl + 2.*a - p.x*.04);
            travel = dir * distance_px.x * (.95+.09*curl+.08*ripple);
            wobble = dir*4.*swell + vec2(1.9*curl+1.1*ripple,1.2*ripple+.55*grain);
            phase += cycles.x*t + .08*sin(p.y*.14);
            shine = vec3(.083,.075,.059)*ripple*sin(p.x*.091-5.*a+curl)*smoothstep(.14,.64,base.g);
        } else if (kind == 2) {
            travel = dir * distance_px.y;
            phase += cycles.y*t + .14*sin(p.x*.13+a*2.);
            wobble = vec2(3.5*sin(p.y*.14+6.*a+curl),2.2*flicker);
            illumination += .074*gain*(flicker+.45*curl);
        } else if (kind == 3) {
            // Smoke keeps short strokes. Cloud phases vary across broad swathes,
            // so the distant sky never flexes with the higher-frequency ripples.
            float reach = dir.y < -.7 ? 29. : distance_px.z;
            travel = dir * reach;
            phase = cycles.z*t + dot(p, vec2(.00063,.0011)) + .025*grain;
            wobble = dir*5.6*swell + vec2(1.15*grain,.7*curl);
        } else if (kind == 4) {
            wobble = dir*distance_px.w*(.82*sin(cycles.w*a+p.x*.013)+.18*grain);
        } else if (kind == 5) {
            // Limit the common multiplier before any one channel saturates.
            float peak = max(base.r,max(base.g,base.b));
            illumination = min(1.+.046*gain*flicker,1./max(.001,peak));
        }
        // Rain passes over open air, never advect the house behind the rain.
        if (kind == 6 || (storm && (kind == 3 || kind == 1))) {
            float lane = p.x + p.y * (storm ? .53 : .37);
            float seed = fract(sin(floor(lane/17.)*43.41)*491.3);
            float thread = 1.-smoothstep(.0,1.65,abs(mod(lane,17.)-2.-seed*13.));
            float drop = fract(p.y/177.-t*(10.+floor(seed*6.))+seed*8.);
            float streak = smoothstep(.76+.11*seed,.955,drop)*(1.-smoothstep(.955,1.,drop));
            shine += vec3(.135,.148,.16)*thread*streak*(.5+.6*seed);
        }
        vec2 step_uv = gain * TEXTURE_PIXEL_SIZE;
        // The zero-weight sample rewinds while its partner is halfway through a stroke.
        vec2 clocks = fract(vec2(phase, phase+.5))-.5;
        float w = smoothstep(.11, .39, abs(clocks.x));
        vec2 uv = UV-wobble*step_uv;
        vec2 offset = travel*step_uv;
        // Keep a single stroke at high-contrast crossings instead of a pair of ghosts.
        vec3 first = texture(TEXTURE, uv-offset*clocks.x).rgb;
        vec3 second = texture(TEXTURE, uv-offset*clocks.y).rgb;
        float contrast = dot(first-second,vec3(.30,.59,.11));
        float blend = clamp(w - contrast * w * (1.-w)*2.5, 0., 1.);
        vec3 ink = mix(first,second,blend);
        COLOR = vec4(ink*illumination + gain*shine,1.) * tint;
    }
}
