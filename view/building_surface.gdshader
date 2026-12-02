shader_type spatial;

uniform vec4 surface_tint : source_color = vec4(0.42, 0.44, 0.42, 1.0);
uniform int surface_kind = 0;

varying vec3 local_point;
varying vec3 local_normal;

float hash_tile(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash_tile(cell), hash_tile(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_tile(cell + vec2(0.0, 1.0)), hash_tile(cell + 1.0), blend.x), blend.y);
}

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 face = abs(normalize(local_normal));
	vec2 p = face.x > face.z ? local_point.zy : local_point.xy;
	if (face.y > 0.77) {
		p = local_point.xz;
	}
	float detail = grain(p * 43.0);
	float coarse = grain(p * 8.0);
	if (surface_kind == 1) {
		float fiber = grain(p * vec2(55.0, 4.0) + coarse * 0.9);
		float splitting = smoothstep(0.64, 0.85, fiber);
		ALBEDO = surface_tint.rgb * (0.66 + fiber * 0.39 + coarse * 0.19 - splitting * 0.23);
		ROUGHNESS = 0.79 + detail * 0.17;
	} else if (surface_kind == 3) {
		float weave = sin(p.x * 140.0) * sin(p.y * 140.0);
		float crease = grain(p * vec2(15.0, 3.5));
		ALBEDO = surface_tint.rgb * (0.82 + crease * 0.15 + detail * 0.08 + weave * 0.035);
		ROUGHNESS = 0.96;
	} else {
		vec2 tile_size = surface_kind == 2 ? vec2(0.21, 0.24) : vec2(0.48, 0.31);
		vec2 tile = p / tile_size;
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		vec2 margins = min(fract(tile), 1.0 - fract(tile));
		float edge = min(margins.x, margins.y) + (detail - 0.5) * 0.06;
		float solid = smoothstep(0.018, 0.080, edge);
		float pigment = hash_tile(floor(tile));
		vec3 finish_color = surface_tint.rgb * (0.72 + pigment * 0.23 + detail * 0.14 + coarse * 0.12);
		ALBEDO = mix(surface_tint.rgb * 0.45, finish_color, solid);
		ROUGHNESS = surface_kind == 2 ? 0.78 : 0.90;
	}
}
