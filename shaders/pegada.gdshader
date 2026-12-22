shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// COLOR.r = tipo (0 casco, .33 casco largo, .66 coelho, 1 sangue), COLOR.a = nitidez
varying flat vec4 c;
void vertex() { c = COLOR; }
float gota(vec2 p, vec2 o, vec2 r) { return 1.0 - smoothstep(0.75, 1.0, length((p - o) / r)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float m = 0.0;
	if (c.r < 0.5) {
		float ab = c.r < 0.2 ? 0.0 : 0.06;
		p.x = abs(p.x);
		m = gota(p, vec2(0.27 + ab - p.y * 0.08, 0.0), vec2(0.2 + ab, 0.72 - ab * 2.0));
		m = max(m, gota(p, vec2(0.38, 0.86), vec2(0.09, 0.1)) * step(0.2, c.r));
	} else if (c.r < 0.85) {
		m = gota(vec2(abs(p.x), p.y), vec2(0.45, -0.45), vec2(0.2, 0.42));
		m = max(m, max(gota(p, vec2(0.1, 0.45), vec2(0.15, 0.18)), gota(p, vec2(-0.12, 0.8), vec2(0.15, 0.18))));
	} else {
		m = max(gota(p, vec2(-0.2, 0.1), vec2(0.42, 0.34)), max(gota(p, vec2(0.45, -0.3), vec2(0.2, 0.17)), gota(p, vec2(0.3, 0.6), vec2(0.13, 0.15))));
	}
	ALBEDO = c.r > 0.85 ? vec3(0.2, 0.014, 0.01) : vec3(0.012, 0.009, 0.007);
	ALPHA = m * c.a;
}
