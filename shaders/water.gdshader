shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Agua parada: ondas de quem entra (drops: x, z, quando, forca), um balanco leve e os pingos da chuva.
uniform vec4 shallow : source_color = vec4(0.40, 0.50, 0.50, 1.0);
uniform vec4 sky : source_color = vec4(0.56, 0.64, 0.64, 1.0);
uniform vec4 drops[8];
uniform float clock = 0.0;
uniform float roofed = 0.0;
uniform float swell = 1.0;
global uniform float rain;
global uniform float gust;
varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.55); }

float height(vec2 p) {
	float h = 0.012 * (0.5 + gust * (1.0 - roofed)) * (sin(p.x * 1.7 + clock * 1.1) + sin(p.y * 2.3 - clock * 0.9 + p.x * 0.6));
	if (swell > 1.0) { // mar: ondas compridas e lentas
		h += 0.012 * swell * (sin(p.x * 0.42 + clock * 0.7 + sin(p.y * 0.11) * 1.4) + 0.7 * sin(p.y * 0.36 - clock * 0.55 + p.x * 0.13));
	}
	for (int i = 0; i < 8; i++) {
		float t = clock - drops[i].z;
		if (t > 6.0 || drops[i].w <= 0.0) { continue; }
		float d = distance(p, drops[i].xy);
		float front = t * 1.6;
		h += drops[i].w * 0.07 * sin((d - front) * 7.0) * exp(-abs(d - front) * 1.5) * exp(-t * 0.7);
	}
	return h;
}

// anel de um pingo por celula, cada um na sua hora
float pings(vec2 p) {
	float s = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 g = p * (3.0 + float(k) * 1.3) + float(k) * 7.7;
		vec2 c = floor(g);
		float n = hash(c);
		float t = fract(clock * (0.8 + 0.5 * n) + n * 7.0);
		float d = distance(fract(g), vec2(0.3 + 0.4 * hash(c + 3.1), 0.3 + 0.4 * hash(c + 9.7)));
		s += step(n, rain * (1.0 - roofed)) * sin((d - t * 0.45) * 40.0) * smoothstep(0.09, 0.0, abs(d - t * 0.45)) * (1.0 - t);
	}
	return s;
}

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += height(at);
}

void fragment() {
	float e = 0.05;
	float h = height(at);
	vec2 slope = vec2(height(at + vec2(e, 0.0)) - h, height(at + vec2(0.0, e)) - h) / e;
	float p = pings(at) * 0.25 * smoothstep(26.0, 6.0, length(VERTEX));
	vec3 n = normalize(vec3(-slope.x - p, 1.0, -slope.y + p));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float crest = smoothstep(0.015, 0.06, abs(slope.x) + abs(slope.y));
	ALBEDO = mix(shallow.rgb, sky.rgb, clamp(rim + 0.25 * crest + 0.3 * abs(p), 0.0, 1.0));
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	ALPHA = clamp(0.62 + 0.36 * rim, 0.0, 0.97);
}
