shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// cada quadrado e uma gota que da a volta em uma caixa em torno da camera
uniform sampler2D alturas : filter_nearest, repeat_enable;
uniform vec3 caixa;
uniform float lado;
uniform float forca = 1.0;
uniform float neva = 0.0;
uniform float luz = 0.6;
varying float a;
void vertex() {
	vec3 vel = mix(vec3(0.9, -9.5, 0.4), vec3(0.35, -1.15, 0.2), neva);
	vec3 b = COLOR.rgb * caixa + vel * TIME * (0.85 + 0.3 * COLOR.a);
	if (neva > 0.5) b.xz += vec2(sin(TIME * 0.9 + COLOR.a * 40.0), cos(TIME * 0.7 + COLOR.r * 40.0)) * 0.35;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = mod(b - cam, caixa) - caixa * 0.5 + cam + vec3(0.0, 1.5, 0.0);
	float teto = textureLod(alturas, p.xz / lado, 0.0).r;
	float some = step(COLOR.a * 0.98, forca) * step(teto, p.y);
	vec3 olho = normalize(cam - p);
	vec3 cima = neva > 0.5 ? normalize(cross(olho, INV_VIEW_MATRIX[0].xyz)) : -normalize(vel);
	vec3 dir = normalize(cross(cima, olho));
	float d = distance(cam, p);
	float larg = mix(0.0045 + d * 0.0011, 0.014 + 0.012 * COLOR.r, neva);
	float comp = mix(0.55, larg * 2.0, neva);
	vec3 w = p + (dir * VERTEX.x * larg + cima * (VERTEX.y - 0.5 * neva) * comp) * some;
	a = some * smoothstep(0.35, 1.2, d) * (1.0 - smoothstep(caixa.x * 0.34, caixa.x * 0.5, d));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	float bolinha = 1.0 - smoothstep(0.5, 1.0, length(vec2(UV.x, UV.y * 2.0 - 1.0)));
	float risco = (1.0 - abs(UV.x)) * smoothstep(0.0, 0.3, UV.y) * (1.0 - UV.y);
	ALBEDO = mix(vec3(0.68, 0.75, 0.84), vec3(0.95, 0.97, 1.0), neva) * luz;
	ALPHA = a * mix(risco * 0.8, bolinha * 0.9, neva);
}
