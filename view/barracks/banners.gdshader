shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_roughness_map : filter_linear_mipmap_anisotropic;
uniform int tier;
instance uniform float training;
varying float elevation;

// Keep the cloth fixed at the crossbar and at the flagpole.
float drape(vec3 p, vec3 bar, float half_width) {
	vec3 d = p-bar;
	return (1.0-smoothstep(half_width*0.85,half_width,abs(d.x))) *
		(1.0-smoothstep(0.012,0.036,abs(d.z))) * smoothstep(0.0,0.19,-d.y) *
		(1.0-smoothstep(0.20,0.26,-d.y));
}

float pennant(vec3 p, vec3 pole) {
	vec3 d = p-pole;
	return smoothstep(0.006,0.13,d.x) * (1.0-smoothstep(0.16,0.19,d.x)) *
		(1.0-smoothstep(0.035,0.059,abs(d.y))) * (1.0-smoothstep(0.048,0.079,abs(d.z)));
}

void vertex() {
	elevation = VERTEX.y;
	float cloth = 0.0;
	float flag = 0.0;
	if (tier == 1) {
		cloth = drape(VERTEX,vec3(-0.008,0.592,0.334),0.103);
	} else if (tier == 2) {
		cloth = drape(VERTEX,vec3(-0.022,0.677,0.377),0.098);
	} else if (tier == 3) {
		cloth = drape(VERTEX,vec3(-0.275,0.45,0.138),0.071) + drape(VERTEX,vec3(0.374,0.45,0.138),0.070);
		flag = pennant(VERTEX,vec3(-0.354,0.669,-0.089)) + pennant(VERTEX,vec3(0.159,0.806,-0.09))
			+ pennant(VERTEX,vec3(0.402,0.666,-0.095));
	} else {
		cloth = drape(VERTEX,vec3(-0.157,0.528,0.303),0.055) + drape(VERTEX,vec3(0.334,0.528,0.299),0.055)
			+ drape(VERTEX,vec3(-0.419,0.381,0.306),0.057);
		flag = pennant(VERTEX,vec3(-0.332,0.781,-0.072))
			+ pennant(VERTEX,vec3(0.083,0.810,0.264));
	}
	float phase = TIME*3.0 + MODEL_MATRIX[3].x*0.8 + MODEL_MATRIX[3].z;
	VERTEX.z += cloth * (0.012+0.011*sin(phase+VERTEX.y*27.0+VERTEX.x*13.0));
	VERTEX.z += flag * (0.033*sin(phase*1.6-VERTEX.x*33.0)+0.011*sin(phase-VERTEX.y*31.0));
	VERTEX.y += flag * 0.008*sin(phase-VERTEX.x*29.0);
}

void fragment() {
	vec3 base = texture(albedo_map,UV).rgb;
	vec3 mr = texture(metal_roughness_map,UV).rgb;
	ALBEDO = base;
	NORMAL_MAP = texture(normal_map,UV).rgb;
	METALLIC = mr.b;
	ROUGHNESS = mr.g;
	float lamp = smoothstep(0.60,0.95,base.r) * smoothstep(0.25,0.59,base.g)
		* (1.0-smoothstep(0.16,0.45,base.b)) * (1.0-smoothstep(0.33,0.56,elevation));
	EMISSION = vec3(1.0,0.46,0.055)*lamp*(0.62+training*0.72+0.10*sin(TIME*6.4+elevation*32.0));
}
