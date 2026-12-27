shader_type spatial;
render_mode cull_disabled;
// Cortina: pregas fixas e o vento da rua (gust, vindo de city.gd). Presa em cima, solta embaixo.
global uniform float gust;
uniform vec4 albedo : source_color = vec4(0.66, 0.70, 0.69, 1.0);
uniform float strength = 0.16;

void vertex() {
	float free = clamp(1.0 - UV.y, 0.0, 1.0);
	free = 1.0 - free;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fold = sin(VERTEX.x * 42.0) * 0.018;
	float air = sin(TIME * 1.3 + w.x * 2.0) * 0.4 + sin(TIME * 2.3 + w.x * 5.0 + VERTEX.y * 2.0) * 0.2;
	VERTEX.z += fold - free * free * strength * (0.35 + gust) * (0.7 + air);
	NORMAL = normalize(vec3(-cos(VERTEX.x * 42.0) * 0.7, 0.0, 1.0));
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.25, 0.28, 0.28);
}
