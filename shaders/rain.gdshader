shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Riscos de chuva numa caixa em volta da camera: cada um cai sozinho e da a volta. Nada chove dentro das caixas `low`/`high`.
uniform vec4 color : source_color = vec4(0.70, 0.77, 0.77, 0.34);
uniform vec3 eye;
uniform vec3 low[10];
uniform vec3 high[10];
uniform int covers = 0;
uniform float ground = 0.0;
global uniform float rain;
global uniform float gust;
varying float fade;

float hash(float n) { return fract(sin(n * 91.345) * 47453.13); }

void vertex() {
	float id = float(INSTANCE_ID);
	const vec3 box = vec3(22.0, 12.0, 22.0);
	vec3 seed = vec3(hash(id), hash(id + 0.37), hash(id + 0.71));
	float speed = 8.5 + 3.0 * seed.y;
	vec3 lean = normalize(vec3(0.10 + 0.22 * gust, -1.0, 0.05));
	vec3 p = seed * box + lean * speed * TIME;
	p = eye + mod(p - eye, box) - box * vec3(0.5, 0.4, 0.5);
	vec3 side = normalize(cross(lean, p - eye));
	float far = distance(p, eye);
	float wide = max(1.0, far * 0.0046 / 0.011); // nunca mais fino que um ponto da tela pequena: senao vira pontilhado
	float tall = 0.6 + 0.6 * seed.z;
	vec3 at = p + side * VERTEX.x * wide + lean * VERTEX.y * tall;
	// a gota some INTEIRA ou fica inteira: esconder so uma ponta a esticaria pela tela
	vec3 a = p + lean * 0.21 * tall;
	vec3 b = p - lean * 0.21 * tall;
	bool hide = seed.z > rain || min(a.y, b.y) < ground;
	for (int i = 0; i < covers; i++) {
		if ((all(greaterThan(a, low[i])) && all(lessThan(a, high[i]))) || (all(greaterThan(b, low[i])) && all(lessThan(b, high[i])))) { hide = true; }
	}
	fade = smoothstep(11.0, 6.0, distance(p.xz, eye.xz)) * smoothstep(0.7, 1.8, far) / sqrt(wide);
	POSITION = hide ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * smoothstep(0.0, 0.3, UV.y);
}
