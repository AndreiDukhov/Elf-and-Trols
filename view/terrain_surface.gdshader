shader_type spatial;
render_mode cull_disabled;

uniform sampler2D trail_mask : filter_linear, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woodland_floor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float board_size = 112.0;
uniform int biome = 0;
uniform bool hunter_fog_enabled = false;
uniform sampler2D hunter_fog : filter_linear, repeat_disable;

varying vec3 world_point;
varying vec3 world_normal;

float hash_cell(vec2 v) {
	vec3 p = fract(vec3(v.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), u.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + 1.0), u.x), u.y);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_point.xz;
	float broad = field(p * 0.082);
	float patches = field(p * 0.61);
	float flecks = field(p * 4.2);
	float grain = field(p * vec2(22.0, 16.0));
	float moisture = broad * 0.63 + patches * 0.37;
	vec2 worn_edge = vec2(patches - 0.5, field(p * 0.69 + 13.7) - 0.5);
	float path = texture(trail_mask, (p + worn_edge * 0.63) / board_size).r;
	float churn = smoothstep(0.23, 0.9, path + (patches - 0.5) * 0.19);
	float slope = 1.0 - abs(normalize(world_normal).y);
	float outcrop = 1.0 - step(0.12, COLOR.b);
	float rock_share = max(outcrop, smoothstep(0.13, 0.58, slope));

	vec3 fern = vec3(0.135, 0.206, 0.087);
	vec3 grass = vec3(0.231, 0.291, 0.115);
	vec3 earth = vec3(0.251, 0.186, 0.115);
	vec3 stone = vec3(0.239, 0.231, 0.210);
	if (biome == 1) {
		fern = vec3(0.204, 0.184, 0.136);
		grass = vec3(0.421, 0.347, 0.172);
		earth = vec3(0.288, 0.207, 0.124);
		stone = vec3(0.283, 0.248, 0.206);
	} else if (biome == 2) {
		fern = vec3(0.139, 0.185, 0.154);
		grass = vec3(0.267, 0.285, 0.211);
		earth = vec3(0.279, 0.251, 0.207);
		stone = vec3(0.249, 0.271, 0.289);
	}
	vec3 turf = mix(fern, grass, smoothstep(0.15, 0.82, moisture));
	turf *= (0.76 + patches * 0.24 + flecks * 0.26 + grain * 0.12) * (0.70 + COLOR.r * 0.42);
	float clover = smoothstep(0.59, 0.76, field(p * 1.7 + vec2(33.0, 4.0)));
	turf = mix(turf, grass * (0.81 + flecks * 0.38), clover * 0.24);
	if (biome == 1) {
		float heather = smoothstep(0.53, 0.73, moisture + clover * 0.07);
		turf = mix(turf, vec3(0.251, 0.162, 0.204) * (0.83 + flecks * 0.44), heather * 0.67);
	}
	float snow = 0.0;
	if (biome == 2) {
		float drift = moisture + clamp(world_point.y * 0.056, 0.0, 0.2);
		snow = smoothstep(0.46, 0.71, drift + flecks * 0.10) * (1.0 - rock_share * 0.87) * (1.0 - churn * 0.46);
		turf = mix(turf, vec3(0.704, 0.765, 0.776) * (0.87 + flecks * 0.15), snow);
	}
	float rut_shape = cos(field(p * 1.15) * 11.0 + (p.x - p.y) * 0.71);
	vec3 road = earth * (0.8 + broad * 0.20 + flecks * 0.21 + rut_shape * 0.07);
	turf = mix(turf, road, churn * 0.78);

	vec2 face = vec2(dot(p, vec2(0.73, 0.68)), world_point.y);
	float strata = face.y * 1.21 + field(p * 0.72) * 1.2 + sin(face.x * 0.44) * 0.35;
	float layers = 1.0 - smoothstep(0.0, 0.18, abs(fract(strata) - 0.25));
	float breaks = field(vec2(face.x * 2.0, face.y * 0.8)) * field(vec2(face.x * 5.8, face.y * 2.0));
	vec3 slate = stone * (0.71 + breaks * 0.29 + flecks * 0.32 + layers * 0.22);
	slate *= 0.79 + smoothstep(0.0, 2.9, world_point.y) * 0.25;
	slate = mix(slate, grass * 0.70, (1.0 - slope) * smoothstep(0.5, 0.78, moisture) * 0.31);
	// Rotate and offset the second sample to break up repeating footprints of the scan.
	vec2 ground_uv = p * 0.46;
	vec2 offset_uv = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * ground_uv * 0.73 + vec2(0.37,0.23);
	vec3 blades = mix(texture(meadow,ground_uv).rgb, texture(meadow,offset_uv).rgb, smoothstep(0.24,0.80,patches)*0.67);
	vec3 track = texture(gravel,ground_uv*0.83).rgb;
	// Patch-scale pigment changes give the turf an underlayer of earth and humus.
	vec3 meadow_color = blades * mix(vec3(0.75, 0.82, 0.61), vec3(1.03, 1.04, 0.96), moisture);
	vec2 floor_uv = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p * 0.29;
	vec3 moss_bed = texture(woodland_floor, floor_uv).rgb;
	moss_bed *= vec3(0.88, 1.18, 1.02);
	float shelter = smoothstep(0.20, 0.71, moisture) * (biome == 0 ? 0.80 : 0.38);
	meadow_color = mix(meadow_color, moss_bed, shelter + (biome == 0 ? 0.15 : 0.0));
	float bare = smoothstep(0.61, 0.83, broad * 0.5 + patches * 0.34 + flecks * 0.16);
	meadow_color = mix(meadow_color, track * vec3(0.82, 0.76, 0.64), bare * 0.68);
	if (biome == 1) { meadow_color *= vec3(1.22,0.93,0.82); }
	vec3 field_color = mix(meadow_color, track * (0.84 + 0.20 * broad), churn * 0.91);
	turf = mix(turf,field_color,0.85*(1.0-snow));
	vec3 axis = pow(abs(normalize(world_normal)),vec3(4.0));
	axis /= max(0.001,axis.x+axis.y+axis.z);
	// Project the big fracture pattern over several metres, with independent
	// samples on the three faces and slight displacement along fault lines.
	vec2 fault = vec2(patches - 0.5, broad - 0.5) * 0.09;
	vec3 rock_scan = texture(cliff,world_point.zy*vec2(0.23,-0.27) + fault).rgb*axis.x
		+ texture(cliff,world_point.xz*0.26 + vec2(0.42, 0.31)).rgb*axis.y
		+ texture(cliff,world_point.xy*vec2(-0.25,-0.29) + fault + vec2(0.61, 0.13)).rgb*axis.z;
	float bedding = world_point.y * 1.42 + field(p * 0.38) * 0.81 + sin(dot(p, vec2(0.74, 0.36))) * 0.17;
	float joint = 1.0 - smoothstep(0.015, 0.15, abs(fract(bedding) - 0.45));
	float exposed = smoothstep(0.05, 0.6, slope);
	slate = mix(slate, rock_scan * (0.83 + 0.30 * breaks), 0.92);
	slate *= mix(vec3(0.70, 0.66, 0.60), vec3(1.06, 1.04, 0.99), smoothstep(0.12, 0.80, broad * 0.46 + patches * 0.54));
	slate *= 1.0 - exposed * joint * (0.08 + 0.14 * patches);
	float moss = (1.0 - smoothstep(0.17, 0.77, slope)) * smoothstep(0.37, 0.68, moisture + flecks * 0.13);
	vec3 moss_color = biome == 2 ? vec3(0.32, 0.36, 0.31) : vec3(0.18, 0.22, 0.09);
	slate = mix(slate, moss_color * (0.61 + 0.45 * flecks), moss * (biome == 1 ? 0.37 : 0.58));
	// Broken mineral soil shows through between the rock face and the turf.
	float bank = smoothstep(0.05, 0.27, slope) * (1.0 - smoothstep(0.28, 0.63, slope)) * (1.0 - outcrop);
	turf = mix(turf, track * vec3(0.72, 0.65, 0.55), bank * 0.73 * (1.0 - snow));
	ALBEDO = mix(turf, slate, rock_share);
	if (hunter_fog_enabled) {
		float fog = texture(hunter_fog, p / board_size).a;
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.34, 0.46, 0.63), fog);
		ALBEDO *= 1.0 - 0.7 * fog;
	}

	float grain_height = mix(grain * 0.025 + flecks * 0.033, layers * 0.054 + breaks * 0.047 - joint * 0.038, rock_share);
	grain_height += mix(dot(field_color,vec3(0.3,0.59,0.11))*0.027, dot(rock_scan,vec3(0.3,0.59,0.11))*0.082,rock_share);
	vec3 view_dx = dFdx(VERTEX);
	vec3 view_dy = dFdy(VERTEX);
	vec3 cross_x = cross(view_dy, NORMAL);
	vec3 cross_y = cross(NORMAL, view_dx);
	float det = dot(view_dx, cross_x);
	if (abs(det) > 0.000001) {
		vec3 bump = (cross_x * dFdx(grain_height) + cross_y * dFdy(grain_height)) / det;
		NORMAL = normalize(NORMAL - bump * min(1.0, 0.42 / max(length(bump), 0.00001)));
	}
	ROUGHNESS = mix(0.93, 0.83, snow);
	SPECULAR = 0.20 + snow * 0.11;
}
