shader_type canvas_item;

float grain(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise_texture(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1, 0)), u.x),
		mix(grain(i + vec2(0, 1)), grain(i + 1.0), u.x), u.y);
}

void fragment() {
	vec2 pixel = UV / SCREEN_PIXEL_SIZE;
	vec2 p = pixel + vec2(0.0, noise_texture(pixel * 0.055) * 3.0);
	float tier = floor(p.y / 70.0);
	p.x += mod(tier, 2.0) * 60.0;
	vec2 block = floor(p / vec2(120.0, 70.0));
	vec2 inside = mod(p, vec2(120.0, 70.0));
	float edge = min(min(inside.x, 120.0 - inside.x), min(inside.y, 70.0 - inside.y));
	float bevel = smoothstep(1.0, 9.0, edge);
	float rough = noise_texture(pixel * 0.13) * 0.25 + noise_texture(pixel * 0.026) * 0.60;
	vec3 mortar = vec3(0.062, 0.049, 0.053);
	vec3 stone = vec3(0.184, 0.164, 0.164) * (0.62 + grain(block) * 0.43 + rough * 0.47);
	vec3 color = mix(mortar, stone, bevel);
	color += vec3(0.036, 0.024, 0.015) * (1.0 - smoothstep(0.15, 0.8, UV.y));
	float vignette = smoothstep(0.2, 0.83, length((UV - 0.5) * vec2(1.2, 0.95)));
	COLOR = vec4(color * (1.0 - vignette * 0.56), 1.0);
}
