shader_type spatial;
render_mode cull_disabled, specular_disabled;
// COLOR.rgb = tom/oclusao, COLOR.a = quanto balanca no vento
global uniform float outono;
global uniform float neve;
uniform float muda = 0.0; // quanto a folha amarela no outono (0 = sempre verde)
uniform float neva = 1.0; // quanto a neve cobre
uniform sampler2D foto : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tom : source_color = vec3(1.0);
uniform float vento = 0.12;
uniform float some_em = 0.0; // distancia em que a planta encolhe ate sumir (0 = nunca)
uniform float translucidez = 0.35;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (some_em > 0.0) {
		float d = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
		VERTEX *= 1.0 - smoothstep(some_em * 0.7, some_em, d);
	}
	float rajada = 0.6 + 0.4 * sin(TIME * 0.35 + w.x * 0.02);
	VERTEX.x += (sin(TIME * 1.4 + w.x * 0.4 + w.z * 0.3) + 0.4 * sin(TIME * 3.7 + w.z * 1.3)) * COLOR.a * vento * rajada;
	VERTEX.z += cos(TIME * 1.1 + w.z * 0.4) * COLOR.a * vento * 0.6 * rajada;
}
void fragment() {
	vec4 t = texture(foto, UV);
	vec2 px = UV * vec2(textureSize(foto, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = t.a * (1.0 + mip * 0.02);
	ALPHA_SCISSOR_THRESHOLD = 0.52;
	vec3 c = t.rgb * tom * COLOR.rgb;
	float luz = dot(t.rgb, vec3(0.4, 0.5, 0.1)) * COLOR.g;
	vec3 seca = luz * mix(vec3(2.1, 1.05, 0.22), vec3(2.0, 0.62, 0.16), fract(COLOR.r * 7.0));
	c = mix(c, seca, outono * muda);
	c = mix(c, luz * vec3(1.15, 0.85, 0.6), neve * muda * 0.8);
	c = mix(c, vec3(0.62, 0.66, 0.73) * (0.45 + 0.55 * COLOR.g), neve * neva * smoothstep(0.35, 0.75, COLOR.g) * 0.6);
	ALPHA -= neve * muda * 0.12;
	ALBEDO = c;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = ALBEDO * translucidez;
}
