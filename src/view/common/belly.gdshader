shader_type canvas_item;
render_mode unshaded;

uniform sampler2D belly : filter_linear_mipmap, repeat_disable;
uniform sampler2D cuts : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 bounds = vec2(0.0, 1.0);
uniform float level : hint_range(0.0, 1.0);
// 20 号文档第四节：水面 = 真水位 + 左右对称、平均为零的起伏 + 平均为零的倾斜（式子同 water_motion.gd offset）。
uniform float amp = 0.0;
uniform float tilt = 0.0;
uniform float phase = 0.0;
uniform float waves = 2.0;
uniform vec2 span = vec2(0.0, 1.0);        // 肚子左右沿（UV）
uniform float line_uv = 0.0;               // 浅色水线有多粗（按 UV 高度）；0 就不画
uniform bool small = false;                // 画出来不到 64 像素高：只留水位和一条水线
uniform float aspect = 1.0;                // 画面宽 ÷ 高，气泡画圆用
uniform vec3 bubbles[5];                   // u、离水底多高（按肚子高度）、半径（按肚子高度）
uniform int bubble_count = 0;
uniform float deep_share = 0.12;
uniform vec4 deep : source_color = vec4(0.247, 0.702, 0.8, 1.0);
uniform vec4 line_color : source_color = vec4(0.89, 0.98, 1.0, 1.0);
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
	float u = clamp((UV.x - span.x) / max(span.y - span.x, 0.0001), 0.0, 1.0);
	float wave = small ? 0.0 : amp * cos(6.2831853 * waves * (u - 0.5)) * cos(phase) + tilt * (u - 0.5);
	float height = bounds.y - bounds.x;
	float top = mix(bounds.y, bounds.x, clamp(level + wave, 0.0, 1.0));
	float inside = texture(belly, UV).a;
	// 只换肚子里纸色的地方：墨线、刀口压在肚子上的部分照旧
	float paper = step(0.55, min(base.r, min(base.g, base.b))) * step(0.5, base.a);
	float fill = inside * paper * step(top, UV.y) * float(level > 0.0);
	// 两种蓝硬边分界：主体是水蓝，深蓝只留在整个肚子最底下固定的一薄层（肚子高度的 12%），
	// 不跟水位走、分界线不起伏，免得看成第二条水位；水位比它还低时整个是深蓝。最上面一条浅色水线
	vec3 color = water.rgb;
	if (!small && UV.y > bounds.y - height * deep_share) {
		color = deep.rgb;
	}
	if (line_uv > 0.0 && UV.y < top + line_uv) {
		color = line_color.rgb;
	}
	if (!small) {
		for (int i = 0; i < 5; i++) {
			if (i >= bubble_count) break;
			vec3 b = bubbles[i];
			float bx = span.x + (span.y - span.x) * b.x;
			float by = bounds.y - b.y * height;
			vec2 d = vec2((UV.x - bx) * aspect, UV.y - by);
			if (length(d) < b.z * height && by > top + b.z * height) {
				color = line_color.rgb;
			}
		}
	}
	base.rgb = mix(base.rgb, color, fill);
	if (show_cuts) {
		vec4 mark = texture(cuts, UV);
		base.rgb = mix(base.rgb, mark.rgb, mark.a);
	}
	// 触发那一下：物品保持原色、肚里的水照常，只在背后垫一块橙色，沿外形等宽往外扩（两圈各 16 个方向取样，
	// 透明度按 0.5 一刀切，边上没有碎角）。去色后是一圈深灰的厚边，也认得出是这件。
	if (pad > 0.0) {
		base.a *= within(UV);
		float hit = 0.0;
		for (int ring = 1; ring <= 2; ring++) {
			float r = float(ring) * 0.5;
			for (int i = 0; i < 16; i++) {
				float a = float(i) * 0.3926991 + 0.05;
				vec2 sample_uv = UV + vec2(cos(a),sin(a)) * pad_uv * r;
				hit = max(hit, step(0.5, texture(TEXTURE,sample_uv).a * within(sample_uv)));
			}
		}
		float solid = step(0.5, base.a);
		base.rgb = mix(accent.rgb, base.rgb, solid);
		base.a = max(solid, hit);
	}
	COLOR = base * tint;
}
