shader_type canvas_item;
// Filtro do mundo: gradacao fria, dithering e poucas cores.
// O ambar NAO e quantizado: ele pertence a identidade, nao ao mundo.
uniform bool enabled = true;
uniform float levels = 26.0;
uniform float dither = 0.8;
uniform float saturation = 0.8;
uniform float exposure = 1.0;
// O corpo na vista: ferida, escuro, bebida, pressa e falta (0 a 1), por main.gd
uniform float wound = 0.0;
uniform float dark = 0.0;
uniform float sway = 0.0;
uniform float rush = 0.0;
uniform float lack = 0.0;
uniform float beat = 0.5;
uniform vec3 shadow_tint : source_color = vec3(0.13, 0.208, 0.188);

float bayer(ivec2 p) {
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[(p.y & 3) * 4 + (p.x & 3)]) / 16.0 - 0.47;
}

void fragment() {
	vec2 at = UV;
	at += sway * 0.012 * vec2(sin(UV.y * 7.0 + TIME * 0.9), sin(UV.x * 6.0 + TIME * 0.7));
	at = mix(at, vec2(0.5), rush * 0.018 * (0.5 + 0.5 * sin(TIME * 7.5)));
	at += lack * 0.0014 * vec2(sin(TIME * 43.0), sin(TIME * 37.0));
	vec3 raw = texture(TEXTURE, at).rgb;
	if (sway > 0.01) { // a segunda imagem, que nao se encaixa na primeira
		vec3 other = texture(TEXTURE, at + vec2(0.022 * sin(TIME * 0.5), 0.006) * sway).rgb;
		raw = mix(raw, other, 0.42 * sway);
	}
	if (rush > 0.01) { // bordas duras
		vec3 near = 0.5 * (texture(TEXTURE, at + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).rgb + texture(TEXTURE, at - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).rgb);
		raw = max(vec3(0.0), raw + (raw - near) * 0.9 * rush) * (1.0 + 0.18 * rush);
	}
	vec3 c = raw * exposure;
	if (enabled) {
		float l = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(vec3(l), c, saturation);
		c = mix(shadow_tint * (0.35 + 1.6 * l), c, smoothstep(0.02, 0.42, l));
		ivec2 px = ivec2(UV / TEXTURE_PIXEL_SIZE);
		c = floor(c * levels + 0.5 + bayer(px) * dither) / levels;
		float amber = smoothstep(0.22, 0.34, raw.r - raw.b) * step(0.5, raw.r);
		c = mix(c, raw, amber);
	}
	// as bordas fecham com a ferida e com a falta, no ritmo do peito
	float edge = length((UV - 0.5) * vec2(1.15, 1.0)) * 1.55;
	float close_ = max(wound, lack * 0.45);
	c *= 1.0 - close_ * smoothstep(1.05 - 0.75 * close_ - 0.06 * beat, 1.25 - 0.3 * close_, edge);
	c *= 1.0 - dark * smoothstep(-0.2, 1.0, edge + dark);
	COLOR = vec4(c, 1.0);
}
