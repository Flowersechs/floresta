shader_type spatial;
render_mode specular_disabled, depth_draw_never;
// chao batido da vila: COLOR.a = quanto cobre
global uniform float neve;
uniform sampler2D terra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foto_neve : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 c = texture(terra, UV).rgb;
	float n = texture(ruido, UV * 0.12).r;
	float luz = dot(c, vec3(0.33));
	c = mix(c, vec3(luz) * vec3(1.15, 0.95, 0.74), 0.55) * mix(0.75, 1.2, n);
	if (neve > 0.0) c = mix(c, texture(foto_neve, UV * 0.7).rgb * vec3(0.66, 0.7, 0.78), smoothstep(0.4, 0.8, neve * (0.45 + n * 0.5)));
	ALBEDO = c;
	ALPHA = smoothstep(0.25, 0.6, COLOR.a + (luz - 0.25) * 0.8 * COLOR.a);
}
