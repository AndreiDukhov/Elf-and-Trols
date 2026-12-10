shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_roughness_map : filter_linear_mipmap_anisotropic;
uniform int tier;
instance uniform vec4 team_color : source_color = vec4(0.7, 0.1, 0.06, 1.0);
varying vec3 model_pos;

void vertex() {
	model_pos = VERTEX;
}

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb;
	vec3 mr = texture(metal_roughness_map, UV).rgb;
	// Restrict dye to the fabric around the doors and the royal standard above the roof.
	bool fabric = tier == 0 || (tier == 4 && model_pos.y > 0.76);
	if (tier == 2) {
		fabric = abs(model_pos.x - 0.045) < 0.085 && model_pos.y > 0.35 && model_pos.y < 0.53 && model_pos.z > 0.16 && model_pos.z < 0.23;
	} else if (tier == 3 || tier == 4) {
		fabric = fabric || (model_pos.y < 0.36 && (model_pos.z > 0.22 || abs(model_pos.x) > 0.38));
	} else if (tier == 1) {
		fabric = abs(model_pos.x + 0.13) < 0.075 && model_pos.y > 0.07 && model_pos.y < 0.32 && model_pos.z > 0.13 && model_pos.z < 0.21;
	}
	float dye = fabric ? smoothstep(0.28, 0.67, (base.r - 3.1 * base.g) / max(base.r, 0.001)) : 0.0;

	ALBEDO = mix(base, team_color.rgb * base.r, dye);
	METALLIC = mr.b;
	ROUGHNESS = mr.g;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
