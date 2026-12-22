shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D alturas : filter_nearest, repeat_enable;
uniform vec3 caixa;
uniform float lado;
uniform float forca = 1.0;
uniform float luz = 0.6;
varying float a;
void vertex() {
	float t = TIME * 3.2 + COLOR.a * 10.0;
	float f = fract(t);
	float n = floor(t);
	vec2 s = fract(sin(vec2(dot(vec2(n, COLOR.r * 91.0), vec2(12.98, 78.23)), dot(vec2(n, COLOR.g * 57.0), vec2(39.34, 11.13)))) * 43758.5);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 xz = cam.xz + (s - 0.5) * 12.0;
	float y = textureLod(alturas, xz / lado, 0.0).r;
	vec3 p = vec3(xz.x, y + 0.01, xz.y);
	float tam = (0.015 + 0.05 * f) * step(COLOR.b, forca) * step(-50.0, y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p + INV_VIEW_MATRIX[0].xyz * VERTEX.x * tam + vec3(0.0, VERTEX.y * tam * 1.3, 0.0), 1.0)).xyz;
	a = (1.0 - f) * 0.5;
}
void fragment() {
	float d = length(vec2(UV.x, UV.y));
	ALPHA = a * smoothstep(0.55, 0.8, d) * (1.0 - smoothstep(0.85, 1.0, d));
	ALBEDO = vec3(0.8, 0.86, 0.93) * luz;
}
