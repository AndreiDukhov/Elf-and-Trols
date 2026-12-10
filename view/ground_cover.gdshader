shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D specimens : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D crowns : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool alpine = false;
uniform sampler2D hunter_fog : filter_linear, repeat_disable;
uniform bool hunter_fog_enabled = false;
uniform float board_size;
varying vec2 world_xz;
varying vec4 plant;

void vertex() {
	plant = INSTANCE_CUSTOM;
	world_xz = MODEL_MATRIX[3].xz;
	float breeze = sin(dot(world_xz, vec2(0.35, 0.18)) + TIME * 1.65);
	float flutter = sin(TIME * 2.4 + plant.g * 23.0 + VERTEX.x);
	if (alpine) {
		VERTEX.y = VERTEX.y * 0.82 - 0.07;
	}
	VERTEX.x += (breeze * 0.035 + flutter * 0.012) * VERTEX.y * VERTEX.y;
}

void fragment() {
	float id = floor(plant.r * 3.0 + 0.5);
	vec2 tile = vec2(mod(id, 2.0), floor(id * 0.5));
	vec2 uv = (tile + mix(vec2(0.004), vec2(0.996), UV)) * 0.5;
	vec4 leaf;
	if (UV2.x > 0.5) {
		leaf = texture(crowns, uv);

	} else {
		leaf = texture(specimens, uv);
	}
	vec3 tint = mix(vec3(0.76, 0.86, 0.70), vec3(1.09, 1.01, 0.86), plant.g);
	vec3 albedo = leaf.rgb * tint * mix(0.55, 0.73, max(UV2.x, 1.0 - UV.y));
	if (alpine) {
		albedo = mix(albedo, vec3(0.49, 0.53, 0.50), smoothstep(0.21, 0.50, leaf.g) * 0.48);
	}
	if (hunter_fog_enabled) {
		float fog = texture(hunter_fog, world_xz / board_size).a;
		albedo *= mix(vec3(1.0), vec3(0.34, 0.46, 0.63), fog) * (1.0 - 0.7 * fog);
	}
	ALBEDO = albedo;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.31;
	ROUGHNESS = 0.94;
SPECULAR = 0.0;
	// Bent foliage sheets are lit like a canopy from either side.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
