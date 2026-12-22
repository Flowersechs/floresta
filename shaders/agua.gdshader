shader_type spatial;
render_mode depth_draw_never, specular_schlick_ggx;
uniform sampler2D ondas : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ceu : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 funda : source_color = vec3(0.07, 0.09, 0.04);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(ondas, wp.xz * 0.09 + TIME * vec2(0.012, 0.007)).xy;
	vec2 b = texture(ondas, wp.xz * 0.23 - TIME * vec2(0.01, 0.017)).xy;
	vec2 g = (a + b - 1.0) * 0.16;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(g.x, 1.0, g.y)), 0.0)).xyz);
	float z = texture(prof, SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
	float fundo = max(0.0, VERTEX.z - p.z / p.w);
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 5.0);
	ALBEDO = funda;
	EMISSION = ceu * f * 0.8;
	ALPHA = clamp(1.0 - exp(-fundo * 1.1) + f * 0.6, 0.0, 0.97) * smoothstep(0.0, 0.12, fundo);
	ROUGHNESS = 0.12; SPECULAR = 0.5;
}
