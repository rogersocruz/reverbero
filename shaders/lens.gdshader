shader_type canvas_item;
// O que se ve por um binoculo (dois circulos que se encontram) ou pelo visor da camera (um quadro), e o escuro em volta.

uniform float amount = 0.0;
uniform float aspect = 1.777;
uniform bool frame = false;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float dark;
	if (frame) {
		vec2 q = abs(p);
		float r = mix(0.95, 0.485, amount);
		float d = max(q.x, q.y);
		dark = smoothstep(r - 0.004, r + 0.004, d);
		// cantos do visor: o que esta dentro sai na foto
		float line = step(abs(d - r + 0.03), 0.0016) * step(r - 0.12, min(q.x, q.y));
		COLOR = mix(vec4(0.03, 0.05, 0.05, dark * 0.93), vec4(0.78, 0.82, 0.82, 0.8), line);
	} else {
		float d = min(length(p - vec2(-0.3, 0.0)), length(p - vec2(0.3, 0.0)));
		float r = mix(1.6, 0.46, amount);
		COLOR = vec4(0.03, 0.05, 0.05, smoothstep(r - 0.03, r, d));
	}
	COLOR.a *= smoothstep(0.0, 0.3, amount);
}
