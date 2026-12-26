// 简化 FXAA（按亮度找边，沿边的垂直方向混一点）。读屏幕，兼容渲染器下也能用。
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;

float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 m = texture(screen, uv).rgb;
	float lm = luma(m);
	float ln = luma(texture(screen, uv + vec2(0.0, -px.y)).rgb);
	float ls = luma(texture(screen, uv + vec2(0.0, px.y)).rgb);
	float le = luma(texture(screen, uv + vec2(px.x, 0.0)).rgb);
	float lw = luma(texture(screen, uv + vec2(-px.x, 0.0)).rgb);
	float lo = min(lm, min(min(ln, ls), min(le, lw)));
	float hi = max(lm, max(max(ln, ls), max(le, lw)));
	float range = hi - lo;
	if (range < max(0.04, hi * 0.125)) {
		COLOR = vec4(m, 1.0);
	} else {
		vec2 dir = vec2(-((ln + ls) - 2.0 * lm), (le + lw) - 2.0 * lm);
		float s = 1.0 / (min(abs(dir.x), abs(dir.y)) + 0.0078);
		dir = clamp(dir * s, vec2(-8.0), vec2(8.0)) * px;
		vec3 a = 0.5 * (texture(screen, uv + dir * (1.0 / 3.0 - 0.5)).rgb + texture(screen, uv + dir * (2.0 / 3.0 - 0.5)).rgb);
		vec3 b = a * 0.5 + 0.25 * (texture(screen, uv - dir * 0.5).rgb + texture(screen, uv + dir * 0.5).rgb);
		float lb = luma(b);
		COLOR = vec4((lb < lo || lb > hi) ? a : b, 1.0);
	}
}
