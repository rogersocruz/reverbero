shader_type spatial;
// Farrapo de nevoa: cartao que olha para a camera, some de perto, ao encostar em paredes e dentro de casa.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(0.36, 0.43, 0.44);
uniform float strength = 0.3;
uniform sampler2D puff : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform float melt = 1.6; // m ate a parede em que ele se desfaz
uniform float near_from = 1.2;
uniform float near_to = 5.0;
uniform float far_from = 16.0;
uniform float far_to = 25.0;
// caixa da kitnet, onde a nevoa nao entra
uniform vec3 home_min = vec3(-0.2, -1.0, -0.2);
uniform vec3 home_max = vec3(7.4, 2.7, 6.1);
varying float dist;
varying vec3 world;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float a = INSTANCE_CUSTOM.x;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
	p.y *= 0.55;
	world = center + INV_VIEW_MATRIX[0].xyz * p.x + INV_VIEW_MATRIX[1].xyz * p.y;
	vec4 v = VIEW_MATRIX * vec4(world, 1.0);
	dist = length(v.xyz);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
	float gap = -behind.z / behind.w + VERTEX.z;
	vec3 outside = max(home_min - world, world - home_max);
	float a = texture(puff, UV).a * COLOR.a * strength;
	a *= smoothstep(near_from, near_to, dist) * (1.0 - smoothstep(far_from, far_to, dist));
	a *= clamp(gap / melt, 0.0, 1.0);
	a *= smoothstep(0.0, 1.2, max(outside.x, max(outside.y, outside.z)));
	ALBEDO = color;
	ALPHA = a;
}
