shader_type spatial;
render_mode fog_disabled;
// Concreto do que e enorme: a nevoa o apaga devagar, e de longe sobra a silhueta. A cor da nevoa vem de town.gd.
uniform vec4 color : source_color = vec4(0.5, 0.55, 0.54, 1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float scale = 0.2;
uniform vec3 fog_color : source_color = vec3(0.33, 0.42, 0.41);
uniform float fog_begin = 3.0;
uniform float fog_end = 42.0;
uniform float last = 230.0; // aqui some de vez
uniform float thin = 1.0; // 0 = sem nevoa
global uniform float wet;
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = abs(normalize(mat3(MODEL_MATRIX) * NORMAL));
}

void fragment() {
	vec3 w = pow(facing, vec3(8.0));
	w /= w.x + w.y + w.z;
	vec3 t = texture(tex, world.zy * scale).rgb * w.x + texture(tex, world.xz * scale).rgb * w.y + texture(tex, world.xy * scale).rgb * w.z;
	// escorridos da forma, nas faces de pe
	float seam = smoothstep(0.03, 0.0, abs(fract(world.y / 2.4) - 0.5) * 2.4 - 0.02) * (1.0 - w.y);
	float d = length(VERTEX);
	float near = smoothstep(fog_begin, fog_end, d);
	float f = (near * 0.84 + 0.16 * smoothstep(fog_end, last, d)) * thin;
	ALBEDO = color.rgb * t * (1.0 - 0.18 * seam) * mix(1.0, 0.72, wet) * (1.0 - f);
	ROUGHNESS = mix(0.95, 0.5, wet);
	EMISSION = fog_color * f;
}
