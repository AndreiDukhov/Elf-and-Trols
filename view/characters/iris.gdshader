shader_type spatial;

uniform sampler2D eye_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 iris_color : source_color = vec4(0.58, 0.35, 0.12, 1.0);
uniform float eyeshine = 0.0;

void fragment() {
	vec4 texel = texture(eye_map, UV);
	float radius = min(distance(UV, vec2(0.292, 0.703)), distance(UV, vec2(0.705, 0.297)));
	float iris = (1.0 - smoothstep(0.095, 0.119, radius)) * smoothstep(0.021, 0.041, radius);
	float grain = dot(texel.rgb, vec3(0.36, 0.51, 0.13));
	ALBEDO = mix(texel.rgb, iris_color.rgb * clamp(grain * 3.8, 0.12, 1.25), iris);
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.24;
	SPECULAR = 0.65;
	EMISSION = iris_color.rgb * iris * eyeshine;
}
