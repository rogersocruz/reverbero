shader_type spatial;
render_mode cull_disabled;
// O fundo do corte: pele, musculo em fibras e o escuro la dentro. As fibras que atravessam (UV2.x > 0) arrebentam quando o corte abre.
uniform vec4 skin : source_color = vec4(0.7, 0.6, 0.55, 1.0);
uniform vec4 flesh : source_color = vec4(0.62, 0.35, 0.17, 1.0);
uniform vec4 deep : source_color = vec4(0.12, 0.05, 0.04, 1.0);
uniform float open_ = 0.0; // 0 fechado, 1 aberto
uniform float run = -1.0; // ate onde a lamina ja passou

float hash(float n) { return fract(sin(n * 127.1) * 43758.55); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = smoothstep(vec2(0.0), vec2(1.0), p - i); float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}

void fragment() {
	float u = UV.x;
	float v = abs(UV.y);
	if (u > run) { discard; }
	float fibre = noise(vec2(u * 38.0, UV.y * 3.0)) * 0.6 + noise(vec2(u * 90.0, UV.y * 6.0)) * 0.4;
	vec3 c;
	if (UV2.x > 0.0) {
		float gap = (open_ - UV2.x) * 2.5;
		if (gap > 0.0 && v < gap + 0.15 * noise(vec2(u * 200.0, 1.0))) { discard; }
		c = mix(flesh.rgb, skin.rgb, 0.18) * (0.7 + 0.5 * fibre);
	} else {
		c = mix(deep.rgb, flesh.rgb * (0.5 + 0.8 * fibre), smoothstep(0.12, 0.6, v + 0.25 * (fibre - 0.5)));
		c = mix(c, mix(skin.rgb, flesh.rgb, 0.35), smoothstep(0.8, 0.92, v + 0.1 * (fibre - 0.5)));
	}
	ALBEDO = c;
	ROUGHNESS = 0.28;
	SPECULAR = 0.6;
}
