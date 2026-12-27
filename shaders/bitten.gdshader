shader_type spatial;
render_mode cull_disabled;
// Comida mordida: some o que esta dentro das bolas das mordidas; por dentro ve-se a polpa.

const int MAX_BITES = 8;
uniform vec3 skin : source_color = vec3(0.5);
uniform vec3 pulp : source_color = vec3(0.75);
uniform float rough = 0.7;
uniform vec4 bites[MAX_BITES]; // centro (no espaco da malha) e raio
uniform int count = 0;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float rim = 1.0;
	for (int i = 0; i < count; i++) {
		// borda de dentes, nao de compasso
		vec3 d = at - bites[i].xyz;
		float r = bites[i].w * (1.0 + 0.05 * sin(atan(d.z, d.x) * 11.0));
		float l = length(d);
		if (l < r) {
			discard;
		}
		rim = min(rim, (l - r) / bites[i].w);
	}
	ALBEDO = (FRONT_FACING ? mix(pulp * 0.8, skin, smoothstep(0.0, 0.07, rim)) : pulp) * COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = FRONT_FACING ? rough : 0.9;
}
