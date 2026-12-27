shader_type spatial;
render_mode depth_draw_never;
// O chao molhado: escurece por igual, junta pocas onde ele e mais baixo, e a chuva faz aneis nelas.
uniform vec4 dark : source_color = vec4(0.09, 0.13, 0.13, 1.0);
uniform vec4 sky : source_color = vec4(0.50, 0.58, 0.58, 1.0);
global uniform float rain;
global uniform float wet;
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.55); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = smoothstep(vec2(0.0), vec2(1.0), p - i);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if (wet < 0.01) { discard; }
	vec2 p = world.xz;
	float low = noise(p * 0.42) * 0.65 + noise(p * 1.3) * 0.35;
	float level = 0.92 - 0.42 * wet;
	float pool = smoothstep(level, level + 0.05, low);
	float d = length(VERTEX);
	float ring = 0.0;
	if (rain > 0.02 && d < 18.0) {
		vec2 g = p * 3.6;
		vec2 c = floor(g);
		float n = hash(c);
		float t = fract(TIME * (0.9 + 0.6 * n) + n * 9.0);
		float r = distance(fract(g), vec2(0.5) + 0.2 * (vec2(hash(c + 1.7), hash(c + 5.3)) - 0.5));
		ring = step(n, rain) * smoothstep(0.06, 0.0, abs(r - t * 0.42)) * (1.0 - t);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(dark.rgb, sky.rgb, clamp(pool * (0.15 + 0.75 * rim) + ring * 0.5, 0.0, 1.0));
	ALPHA = clamp(0.34 * wet + pool * 0.42 + ring * 0.3 * (0.4 + pool), 0.0, 0.85);
	ROUGHNESS = mix(0.5, 0.08, pool);
	SPECULAR = 0.5;
}
