shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// A beira do mar: areia molhada e uma lingua de espuma que vai e vem. UV.x = metros ao longo, UV.y = metros desde a rua.
uniform vec4 pale : source_color = vec4(0.78, 0.83, 0.82, 1.0);
uniform vec4 wet : source_color = vec4(0.24, 0.31, 0.31, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.55); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * 6.2831853 / 66.0; // emenda com a quadra ao lado
	float beat = TIME * 0.7;
	float reach = 1.7 * (0.5 + 0.5 * sin(beat + 0.5 * sin(x * 2.0))) + 0.5 * sin(x * 5.0 + beat * 0.4) + 0.25 * sin(x * 13.0);
	float line = 16.4 - reach; // ate onde a onda sobe agora
	float high = 13.9 + 0.5 * sin(x * 5.0) + 0.25 * sin(x * 13.0);
	float lace = noise(UV * vec2(3.2, 3.2) + vec2(0.0, beat * 0.5)) * 0.6 + noise(UV * 8.5) * 0.4;
	float front = smoothstep(line - 0.06, line + 0.05, UV.y) * smoothstep(line + 0.55, line + 0.1, UV.y);
	float trail = smoothstep(line, line + 0.3, UV.y) * smoothstep(line + 4.5, line + 0.5, UV.y) * smoothstep(0.52, 0.66, lace);
	float foam = clamp(front * (0.55 + 0.6 * lace) + 0.75 * trail, 0.0, 1.0);
	float damp = smoothstep(high - 0.4, high + 0.5, UV.y) * smoothstep(18.0, 16.0, UV.y) * 0.5;
	ALBEDO = mix(wet.rgb, pale.rgb, foam);
	ROUGHNESS = mix(0.25, 0.8, foam);
	ALPHA = max(damp, foam * 0.9);
}
