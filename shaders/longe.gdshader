shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
// arvore distante: retrato da propria arvore, girado para a camera
uniform sampler2D retratos : source_color, filter_linear_mipmap, repeat_disable;
uniform float colunas = 4.0;
global uniform float outono;
global uniform float neve;
varying vec3 nw;
varying float muda;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 d = CAMERA_POSITION_WORLD - o; d.y = 0.0; d = normalize(d + vec3(0.0001));
	vec3 r = cross(vec3(0, 1, 0), d);
	nw = normalize(d * 0.4 + r * sign(VERTEX.x) * 0.5 + vec3(0, 0.7, 0));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + r * VERTEX.x * s + vec3(0, VERTEX.y * s, 0), 1.0)).xyz;
	muda = step(1.5, INSTANCE_CUSTOM.x);
	UV.x = (UV.x + INSTANCE_CUSTOM.x) / colunas;
}
void fragment() {
	vec4 t = texture(retratos, UV);
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.35;
	vec3 c = t.rgb * COLOR.rgb;
	float luz = dot(t.rgb, vec3(0.4, 0.5, 0.1));
	float folha = smoothstep(0.0, 0.05, t.g - t.r * 0.98);
	c = mix(c, luz * mix(vec3(2.1, 1.05, 0.22), vec3(2.0, 0.62, 0.16), fract(COLOR.r * 7.0)), outono * muda * folha);
	c = mix(c, luz * vec3(1.15, 0.85, 0.6), neve * muda * folha * 0.8);
	c = mix(c, vec3(0.62, 0.66, 0.73) * (0.4 + luz * 1.6), neve * folha * 0.45);
	ALBEDO = c;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
