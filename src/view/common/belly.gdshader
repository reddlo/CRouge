shader_type canvas_item;
render_mode unshaded;

uniform sampler2D belly : filter_linear_mipmap, repeat_disable;
uniform sampler2D cuts : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 bounds = vec2(0.0, 1.0);
uniform float level : hint_range(0.0, 1.0);
uniform bool show_cuts = false;
uniform vec4 water : source_color = vec4(0.37647, 0.83922, 0.90196, 1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float surface = mix(bounds.y, bounds.x, level);
	float fill = texture(belly, UV).a * step(surface, UV.y) * float(level > 0.0);
	base.rgb = mix(base.rgb, water.rgb, fill);
	if (show_cuts) {
		vec4 mark = texture(cuts, UV);
		base.rgb = mix(base.rgb, mark.rgb, mark.a);
	}
	COLOR = base * tint;
}
