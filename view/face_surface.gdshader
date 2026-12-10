shader_type spatial;

uniform sampler2D face_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 skin_multiplier = vec3(1.0);
uniform vec4 iris_tint : source_color = vec4(0.35, 0.23, 0.12, 1.0);
uniform bool custom_iris = false;

void fragment() {
	vec3 base = texture(face_color, UV).rgb * skin_multiplier;
	if (custom_iris) {
		vec2 eye = vec2(abs(UV.x - 0.496) - 0.088, UV.y - 0.321);
		float radius = length(eye * vec2(2.0, 1.0));
		float iris = (1.0 - smoothstep(0.020, 0.030, radius)) * smoothstep(0.005, 0.013, radius);
		base = mix(base, iris_tint.rgb * (0.32 + dot(base, vec3(0.34))), iris * 0.88);
	}
	ALBEDO = base;
	ROUGHNESS = 0.68;
	SPECULAR = 0.28;
}
