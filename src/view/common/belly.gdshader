shader_type canvas_item;
render_mode unshaded;

uniform sampler2D belly : filter_linear_mipmap, repeat_disable;
uniform sampler2D cuts : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 bounds = vec2(0.0, 1.0);
uniform float level : hint_range(0.0, 1.0);
uniform bool show_cuts = false;
uniform vec4 water : source_color = vec4(0.37647, 0.83922, 0.90196, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.44706, 0.18039, 1.0);
uniform vec2 pad_uv = vec2(0.0);
uniform float pad = 0.0;
uniform bool solid_accent = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
	vec2 edge = sign(UV - vec2(0.5));
	VERTEX += edge * pad;
	UV += edge * pad_uv;
}

float within(vec2 uv) {
	return float(all(equal(uv, clamp(uv, vec2(0.0), vec2(1.0)))));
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
	// 八向偏刀拓出实色垫版。只在这一件响起时采样，轮廓外不作模糊。
	if (pad > 0.0) {
		if (solid_accent) {
			// 把整张垫版换成响橙。墨壁和仍在肚里的水保留，落下来的东西才看得出出处。
			float ink = 1.0 - step(0.22, max(base.r, max(base.g, base.b)));
			base.rgb = mix(accent.rgb, base.rgb, max(ink,fill));
		}
		base.a *= within(UV);
		float hit = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.785398 + 0.07;
			vec2 sample_uv = UV + vec2(cos(a),sin(a)) * pad_uv;
			hit = max(hit, texture(TEXTURE,sample_uv).a * within(sample_uv));
		}
		base.rgb = mix(accent.rgb, base.rgb, base.a);
		base.a = max(base.a,hit);
	}
	COLOR = base * tint;
}
