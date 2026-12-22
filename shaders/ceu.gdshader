shader_type sky;
uniform sampler2D nuvens : filter_linear_mipmap, repeat_enable;
uniform vec3 topo : source_color = vec3(0.2, 0.4, 0.75);
uniform vec3 horizonte : source_color = vec3(0.7, 0.8, 0.88);
uniform vec3 cor_sol : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 dir_sol = vec3(0, 1, 0);
uniform float noite = 0.0;
uniform float nublado = 0.0;
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizonte, topo, pow(y, 0.5));
	float s = max(dot(EYEDIR, dir_sol), 0.0);
	c += cor_sol * (pow(s, 12.0) * 0.22 + pow(s, 200.0) * 0.4 + smoothstep(0.9994, 0.9997, s) * 6.0) * (1.0 - noite);
	vec3 lua = normalize(vec3(-dir_sol.x, -dir_sol.y, dir_sol.z));
	c += vec3(0.75, 0.8, 0.9) * (smoothstep(0.99965, 0.9998, dot(EYEDIR, lua)) + 0.05 * pow(max(dot(EYEDIR, lua), 0.0), 60.0)) * noite;
	vec3 q = floor(EYEDIR * 220.0);
	float h = fract(sin(dot(q, vec3(12.9, 78.2, 37.7))) * 43758.5);
	c += vec3(step(0.9985, h)) * noite * 0.7 * smoothstep(0.0, 0.2, y);
	if (EYEDIR.y > 0.01) {
		vec2 u = EYEDIR.xz / (EYEDIR.y + 0.18);
		float n = texture(nuvens, u * 0.09 + TIME * 0.0012).r * 0.7 + texture(nuvens, u * 0.31 - TIME * 0.0017).r * 0.3;
		float d = smoothstep(mix(0.5, 0.12, nublado), mix(0.74, 0.36, nublado), n) * smoothstep(0.01, 0.2, EYEDIR.y);
		vec3 luz = mix(horizonte * 1.05 + cor_sol * 0.18, vec3(0.03, 0.04, 0.06), noite);
		luz = mix(luz, vec3(dot(luz, vec3(0.33))) * vec3(0.68, 0.72, 0.78), nublado * 0.85);
		c = mix(c, luz * mix(1.05, 0.72, smoothstep(mix(0.6, 0.35, nublado), 0.85, n)), d * mix(0.85, 1.0, nublado));
	}
	c = mix(c, vec3(dot(horizonte, vec3(0.33))) * vec3(0.7, 0.74, 0.8), nublado * 0.9 * (1.0 - smoothstep(0.0, 0.22, EYEDIR.y)));
	COLOR = c;
}
