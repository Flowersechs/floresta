shader_type spatial;
render_mode specular_disabled;
// COLOR (por vertice): r = grama/musgo, g = lama, b = rocha
uniform sampler2D folhas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhas_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D foto_neve : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef BOCA
uniform vec4 bocas[4]; // cavernas: xyz = chao da boca, w = angulo
uniform int qtd_bocas = 0;
#endif
global uniform float outono;
global uniform float neve;
global uniform float molhado;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; UV = wp.xz * 0.32; TANGENT = vec3(1, 0, 0); BINORMAL = vec3(0, 0, 1); }
void fragment() {
#ifdef BOCA
	for (int i = 0; i < qtd_bocas; i++) {
		vec3 r = wp - bocas[i].xyz;
		vec2 d = vec2(cos(bocas[i].w), sin(bocas[i].w));
		float s = dot(r.xz, d);
		float l = dot(r.xz, vec2(-d.y, d.x)) / 1.9;
		float y = (r.y + 0.07 * max(0.0, s - 2.0)) / 2.9;
		if (s > 0.1 && s < 13.0 && y > -0.4 && l * l + max(y, 0.0) * max(y, 0.0) < 1.0 - texture(ruido, wp.xz * 0.11 + wp.y * 0.13).r * 0.45) discard;
	}
#endif
	float n = texture(ruido, wp.xz * 0.037).r;
	float macro = texture(ruido, wp.xz * 0.006).r;
	vec3 f = texture(folhas, UV).rgb;
	f = mix(vec3(dot(f, vec3(0.33))), f, 0.8) * vec3(0.92, 0.8, 0.72);
	// a borda entre materiais segue o claro/escuro da foto, sem degrade borrado
	float detalhe = dot(f, vec3(0.6)) + n * 0.8 - 0.7;
	vec3 c = mix(f, texture(lama, UV).rgb * 0.75, smoothstep(0.35, 0.65, COLOR.g + detalhe * 0.3));
	c = mix(c, texture(grama, UV * 0.8).rgb * vec3(0.6, 0.74, 0.5), smoothstep(0.35, 0.7, COLOR.r + detalhe * 0.55));
	c = mix(c, c * vec3(1.35, 0.95, 0.5), outono * COLOR.r * 0.7);
	c = mix(c, texture(rocha, UV * 0.4).rgb, smoothstep(0.35, 0.65, COLOR.b + detalhe * 0.35));
	if (neve > 0.0) {
	float cobre = smoothstep(0.25, 0.6, neve * 1.25 - 0.35 * (1.0 - n) - COLOR.b * 0.45 - COLOR.g * 0.5);
	c = mix(c, texture(foto_neve, UV * 0.7).rgb * vec3(0.72, 0.76, 0.84), cobre * 0.93);
	}
	c *= mix(1.0, 0.66 + 0.12 * n, molhado);
	ALBEDO = c * mix(0.62, 1.12, macro);
	NORMAL_MAP = texture(folhas_n, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
}
