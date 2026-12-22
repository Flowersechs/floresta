shader_type spatial;
// COLOR.rgb = cor do pelo; COLOR.a: 0 corpo (pelo corre para tras), 0.5 pernas (pelo desce), 0.9+ liso e brilhante (olho, presa)
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float fio = 1.0; // animais pequenos tem o pelo mais fino em relacao ao corpo
varying vec3 r;
varying vec3 nr;
void vertex() { r = CUSTOM0.xyz * fio; nr = NORMAL; }
void fragment() {
	float liso = step(0.8, COLOR.a);
	float desce = step(0.3, COLOR.a);
	// fios: ruido esticado na direcao do pelo, com leve ondulacao
	vec3 q = mix(r.xyz, vec3(r.x, r.z, r.y), desce);
	float onda = texture(ruido, r.zy * 0.7).r * 0.012;
	vec3 w = pow(abs(normalize(nr)), vec3(3.0));
	float lado = texture(ruido, vec2(q.z * 0.8, (q.y + onda) * 9.0)).r;
	float cima = texture(ruido, vec2(q.z * 0.8, (q.x + onda) * 9.0)).r;
	float f = mix(lado, cima, clamp(w.y / (w.x + w.y + w.z), 0.0, 1.0));
	float fino = texture(ruido, vec2(q.z * 2.6, (q.y + q.x + onda) * 24.0)).r;
	float mancha = texture(ruido, r.zy * 0.35 + r.x * 0.2).r;
	float s = smoothstep(0.25, 0.75, f * 0.6 + fino * 0.4);
	vec3 c = COLOR.rgb * mix(mix(0.72, 1.25, s) * mix(0.85, 1.15, mancha), 1.0, liso);
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c * (1.0 + borda * 0.9 * (1.0 - liso));
	ROUGHNESS = mix(0.92, 0.12, liso);
	SPECULAR = mix(0.12, 0.6, liso);
}
