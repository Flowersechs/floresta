shader_type spatial;
render_mode fog_disabled;
uniform sampler2D rocha : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cor : source_color;
uniform float brilho = 0.0;
varying vec3 p;
varying vec3 n;
void vertex() { p = VERTEX; n = abs(NORMAL); }
void fragment() {
	vec2 u = n.x > n.y && n.x > n.z ? p.yz : (n.y > n.z ? p.xz : p.xy);
	vec3 r = texture(rocha, u * 0.6).rgb * 0.5;
	float v = texture(ruido, u * 0.55).r;
	float veio = smoothstep(0.53, 0.6, v);
	ALBEDO = mix(r, cor * (0.6 + 0.8 * texture(ruido, u * 2.3).r), veio);
	ROUGHNESS = mix(0.95, 0.5, veio);
	SPECULAR = mix(0.15, 0.35, veio);
	AO = 0.03;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = cor * brilho * veio;
}
