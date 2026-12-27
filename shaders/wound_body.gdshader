shader_type spatial;
render_mode cull_disabled;
// Roupa e pele de quem foi cortado. O corte vive na pose ORIGINAL do corpo (CUSTOM0 guarda onde cada ponto
// fica nela), entao ele acompanha a pele quando a pessoa se mexe. Aqui so se abre o buraco; a carne e outra malha (wound.gd).
const int MAX = 16;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D cloth : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float cutout = 0.0; // cabelo: abaixo disto e buraco
uniform float rough = 0.9;
uniform vec4 blood : source_color = vec4(0.1, 0.05, 0.04, 1.0);
uniform int count = 0;
uniform vec3 at[MAX];
uniform vec3 along[MAX];
uniform vec3 across[MAX];
uniform vec3 out_way[MAX];
uniform vec4 size[MAX]; // meio comprimento, meia largura agora, ate onde a lamina ja passou (-1..1), semente
uniform float age[MAX]; // segundos sangrando
varying vec3 rest;

float hash(float n) { return fract(sin(n * 127.1) * 43758.55); }
float noise(float x) { float i = floor(x); return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, x - i)); }

void vertex() { rest = CUSTOM0.xyz; }

void fragment() {
	vec4 t = texture(cloth, UV);
	if (t.a < cutout) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 c = COLOR.rgb * albedo.rgb * t.rgb;
	float wet = 0.0;
	for (int i = 0; i < count; i++) {
		vec3 d = rest - at[i];
		float h = dot(d, out_way[i]);
		if (abs(h) > 0.09) { continue; }
		float u = dot(d, along[i]) / size[i].x;
		float v = dot(d, across[i]);
		float s = size[i].w;
		float ragged = 1.0 + 0.5 * (noise(u * 7.0 + s) - 0.5) + 0.25 * (noise(u * 23.0 + s * 3.0) - 0.5);
		float edge = size[i].y * max(0.0, 1.0 - u * u) * ragged;
		if (abs(u) < 1.0 && u < size[i].z && abs(v) < edge && h > -0.5 * size[i].x) { discard; } // so o lado do golpe, nao as costas do braco
		// beira molhada
		float past = step(u, size[i].z);
		float r = length(vec2(max(0.0, abs(u) - 0.8) * size[i].x, max(0.0, abs(v) - edge)));
		float soak = 0.006 + 0.03 * (1.0 - exp(-age[i] * 0.35));
		wet = max(wet, past * (1.0 - smoothstep(soak * 0.35, soak, r + 0.008 * noise(rest.x * 90.0 + rest.y * 70.0))));
		// escorre para baixo em fios
		float lane = noise(rest.x * 60.0 + rest.z * 60.0 + s);
		float fall = -d.y / max(0.001, 0.05 + 0.3 * lane * lane * (1.0 - exp(-age[i] * 0.12)));
		float side = smoothstep(1.0, 0.75, abs(dot(d.xz, normalize(along[i].xz + vec2(1e-4)))) / (size[i].x * 0.9 + 0.01));
		wet = max(wet, step(0.0, -d.y) * smoothstep(1.0, 0.7, fall) * side * smoothstep(0.42, 0.6, lane) * past * smoothstep(0.3, 1.5, age[i]));
	}
	ALBEDO = mix(c, blood.rgb, wet * 0.93);
	ROUGHNESS = mix(rough, 0.35, wet);
	SPECULAR = 0.4;
}
