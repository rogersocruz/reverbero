shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// Mancha de liquido: borda irregular, cresce de dentro para fora, brilha enquanto fresca.
instance uniform vec4 tint : source_color = vec4(0.14, 0.07, 0.07, 1.0);
instance uniform float seed = 0.0;
instance uniform float spread = 1.0; // 0..1: quanto ja escorreu
instance uniform float strength = 1.0;
instance uniform float fresh = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.55); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = smoothstep(vec2(0.0), vec2(1.0), p - i);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x);
	float edge = 0.62 + 0.3 * (noise(vec2(cos(a), sin(a)) * 1.6 + seed) - 0.5) + 0.22 * (noise(vec2(cos(a), sin(a)) * 5.0 + seed * 1.7) - 0.5);
	float r = length(p) / max(0.02, spread);
	float body = smoothstep(edge, edge - 0.07, r);
	// respingos soltos em volta
	vec2 g = p * 7.0 + seed;
	float dot_ = step(0.86, hash(floor(g))) * smoothstep(0.32, 0.2, distance(fract(g), vec2(0.5))) * step(length(p), 0.93);
	float m = max(body, dot_ * step(0.5, spread));
	if (m * strength < 0.03) { discard; }
	ALBEDO = tint.rgb * (0.8 + 0.4 * noise(p * 6.0 + seed));
	ALPHA = m * strength * tint.a;
	ROUGHNESS = mix(0.75, 0.12, fresh);
	SPECULAR = 0.5;
}
