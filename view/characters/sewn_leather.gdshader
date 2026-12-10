shader_type spatial;
render_mode cull_disabled;

uniform sampler2D hide_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(0.82, 0.72, 0.60, 1.0);

void fragment() {
	vec3 leather = texture(hide_map, UV * vec2(0.65, 1.0)).rgb * dye.rgb;
	float edge = min(UV.x, 1.0 - UV.x);
	float groove = 1.0 - smoothstep(0.007, 0.018, abs(edge - 0.065));
	float period = fract(UV.y * 13.0 + UV.x * 0.65);
	float seam = groove * smoothstep(0.09, 0.25, period) * (1.0 - smoothstep(0.73, 0.90, period));
	float fade = 1.0 - smoothstep(0.016, 0.035, fwidth(UV.y));
	ALBEDO = mix(leather * (1.0 - groove * 0.20 * fade), vec3(0.34, 0.23, 0.13), seam * 0.82 * fade);
	NORMAL_MAP = texture(relief, UV * vec2(0.65, 1.0)).rgb;
	NORMAL_MAP_DEPTH = 0.46;
	ROUGHNESS = 0.75;
}
