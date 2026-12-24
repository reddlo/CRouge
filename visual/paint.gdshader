shader_type canvas_item;
render_mode unshaded;

// All distances in original 1920x1080 pixels. Integer cycle counts close the loop.
uniform float seconds = 8.0;
uniform float strength = 1.0;
uniform vec4 distance_px = vec4(19.0, 19.0, 43.0, 6.6); // river, flame, air, reeds
uniform vec4 cycles = vec4(4., 10., 1., 3.);
uniform sampler2D field : filter_linear, repeat_disable;
uniform bool moving;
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
        float phase = dot(p,vec2(.001,.004)) + .12*grain;
        vec2 travel = vec2(0.);
        vec2 wobble = vec2(0.);
        vec3 shine = vec3(0.);
        float illumination = 1.;
        vec3 base = texture(TEXTURE,UV).rgb;
        float flicker = sin(7.*a) + .57*sin(12.*a+.9) + .32*sin(19.*a);
        int kind = int(round(texelFetch(field, ivec2(UV*vec2(textureSize(field,0))),0).a*255./40.));
        if (kind == 1) {
            float ripple = sin(p.y*.36 + .8*curl + 2.*a - p.x*.04);
            travel = dir * distance_px.x * (.91+.17*curl+.13*ripple);
            wobble = vec2(1.4*curl+.8*ripple,.87*ripple+.35*grain);
            phase += cycles.x*t + .16*sin(p.y*.19);
            shine = vec3(.083,.075,.059)*ripple*sin(p.x*.091-5.*a+curl)*smoothstep(.14,.64,base.g);
        } else if (kind == 2) {
            travel = dir * distance_px.y;
            phase += cycles.y*t + .14*sin(p.x*.13+a*2.);
            wobble = vec2(2.8*sin(p.y*.14+6.*a+curl),1.8*flicker);
            illumination += .074*gain*(flicker+.45*curl);
        } else if (kind == 3) {
            // Smoke keeps short strokes. Cloud phases vary across broad swathes,
            // so the distant sky never flexes with the higher-frequency ripples.
            float reach = dir.y < -.7 ? 12. : distance_px.z;
            travel = dir * reach;
            phase = cycles.z*t + dot(p, vec2(.00063,.0011)) + .025*grain;
            wobble = dir*1.45*sin(a+dot(p,vec2(.007,.005))) + vec2(.34*grain,.27*curl);
        } else if (kind == 4) {
            wobble = dir*distance_px.w*(.82*sin(cycles.w*a+p.x*.013)+.18*grain);
        } else if (kind == 5) {
            illumination += .046*gain*flicker;
        }
        vec2 step_uv = gain * TEXTURE_PIXEL_SIZE;
        // The zero-weight sample rewinds while its partner is halfway through a stroke.
        vec2 clocks = fract(vec2(phase, phase+.5))-.5;
        float w = smoothstep(0., .5, abs(clocks.x));
        vec2 uv = UV-wobble*step_uv;
        vec2 offset = travel*step_uv;
        vec3 ink = mix(texture(TEXTURE, uv-offset*clocks.x).rgb,
                       texture(TEXTURE, uv-offset*clocks.y).rgb, w);
        COLOR = vec4(ink*illumination + gain*shine,1.) * tint;
    }
}
