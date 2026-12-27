shader_type spatial;
render_mode unshaded;
// Programas da TV: estados, nao noticias. -1 = desligada.
uniform int channel = -1;
uniform bool broken = false;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	vec2 u = floor(UV * vec2(64.0, 52.0)) / vec2(64.0, 52.0);
	vec3 c = vec3(0.012, 0.02, 0.021);
	if (!broken && channel == 0) {
		float col = floor(u.x * 40.0);
		float y = fract(u.y - TIME * (0.9 + h(vec2(col, 1.0))) + h(vec2(col, 7.0)));
		c = mix(vec3(0.07, 0.12, 0.13), vec3(0.5, 0.62, 0.64), step(0.86, y) * 0.8);
	} else if (!broken && channel == 1) {
		float w = 0.45 + 0.05 * sin(u.x * 9.0 + TIME * 0.9) + 0.03 * sin(u.x * 21.0 - TIME * 1.3);
		float b = 0.5 + 0.5 * sin((u.y - w) * 60.0 - TIME * 1.5);
		c = u.y < w ? vec3(0.3, 0.39, 0.4) : mix(vec3(0.03, 0.09, 0.1), vec3(0.18, 0.31, 0.32), b * (1.2 - u.y));
	} else if (!broken && channel == 2) {
		float r = 0.2 + 0.12 * sin(TIME * 1.25);
		float d = length((u - 0.5) * vec2(1.16, 1.0));
		c = mix(vec3(0.06, 0.1, 0.105), vec3(0.6, 0.7, 0.7), smoothstep(r + 0.03, r, d));
	}
	ALBEDO = c;
}
