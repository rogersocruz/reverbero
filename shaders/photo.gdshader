shader_type spatial;
// Fotografia instantanea: nasce palida e a imagem aparece aos poucos.
uniform sampler2D picture : source_color, filter_nearest;
uniform float develop : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 blank = vec3(0.32, 0.38, 0.36);
	vec3 c = texture(picture, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	// primeiro as sombras, depois a luz, por fim a cor
	vec3 shown = mix(vec3(l), c, smoothstep(0.45, 1.0, develop));
	c = mix(blank, shown, smoothstep(0.05, 0.8, develop));
	ALBEDO = c * 0.2;
	EMISSION = c * 0.9;
	ROUGHNESS = 0.4;
}
