shader_type spatial;
render_mode cull_disabled;

uniform sampler2D trail_mask : filter_linear, repeat_disable;
uniform float board_size = 64.0;

varying vec3 world_point;
varying vec3 world_normal;

float hash_2d(vec2 point) {
	vec3 p = fract(vec3(point.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 uv = fract(point);
	vec2 ease = uv * uv * (3.0 - 2.0 * uv);
	return mix(
		mix(hash_2d(cell), hash_2d(cell + vec2(1.0, 0.0)), ease.x),
		mix(hash_2d(cell + vec2(0.0, 1.0)), hash_2d(cell + vec2(1.0)), ease.x),
		ease.y
	);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 plane = world_point.xz;
	float broad = value_noise(plane * 0.19);
	float flecks = value_noise(plane * 3.75);
	float grain = value_noise(plane * 14.0);
	float tonal_shift = (broad - 0.5) * 0.31 + (flecks - 0.5) * 0.15 + (grain - 0.5) * 0.095;
	vec3 ground = COLOR.rgb * (1.0 + tonal_shift);
	vec3 moss = vec3(0.34, 0.45, 0.22);
	float moss_amount = smoothstep(0.48, 0.76, broad + (flecks - 0.5) * 0.16) * 0.20;
	ground = mix(ground, moss * (0.72 + flecks * 0.37), moss_amount);

	float path = texture(trail_mask, plane / board_size).r;
	float trail = smoothstep(0.21, 0.91, path + (flecks - 0.5) * 0.19);
	vec3 packed_earth = vec3(0.46, 0.39, 0.26) * (0.81 + broad * 0.20 + flecks * 0.12);
	ground = mix(ground, packed_earth, 0.67 * trail);

	float inclination = 1.0 - abs(normalize(world_normal).y);
	float cliff = smoothstep(0.26, 0.66, inclination);
	float strata_position = world_point.y * 1.12 + value_noise(plane * 0.49) * 1.05;
	float strata = smoothstep(0.37, 0.58, fract(strata_position));
	vec3 shale = mix(vec3(0.19, 0.23, 0.23), vec3(0.32, 0.30, 0.25), broad);
	shale *= 0.84 + strata * 0.17 + flecks * 0.19 + grain * 0.09;
	ALBEDO = mix(ground, shale, cliff);
	ROUGHNESS = 0.94;
	SPECULAR = 0.18;
}
