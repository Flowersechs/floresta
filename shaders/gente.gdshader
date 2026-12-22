shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tom = vec3(1.0);
uniform float satura = 1.0;
uniform float corte = 0.0; // cabelo e sobrancelha: recorte pela transparencia da foto
uniform float pele = 0.0;
void fragment() {
	vec4 t = texture(foto, UV);
	if (corte > 0.0 && t.a < corte) discard;
	vec3 c = mix(vec3(dot(t.rgb, vec3(0.3, 0.55, 0.15))), t.rgb, satura) * tom;
	ALBEDO = c;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = c * vec3(0.22, 0.1, 0.07) * pele; // a luz atravessa um pouco a pele
}
