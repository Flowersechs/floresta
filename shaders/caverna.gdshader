shader_type spatial;
render_mode cull_disabled, fog_disabled, specular_disabled;
// COLOR.g > 0.5 = parte acima do terreno
// COLOR.r = quanto da luz do dia chega ali (so afeta a luz ambiente; a lanterna ilumina normal)
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = NORMAL; }
void fragment() {
	if (COLOR.g > 0.5) discard;
	vec3 w = pow(abs(normalize(n)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 c = texture(foto, p.zy * 0.3).rgb * w.x + texture(foto, p.xz * 0.3).rgb * w.y + texture(foto, p.xy * 0.3).rgb * w.z;
	c = mix(vec3(dot(c, vec3(0.34))), c, 0.4) * vec3(1.0, 0.96, 0.9);
	float m = texture(ruido, p.xz * 0.05 + p.y * 0.08).r;
	ALBEDO = c * mix(0.65, 1.25, m);
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.0;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
