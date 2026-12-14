shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_roughness_map : filter_linear_mipmap_anisotropic;
uniform int tier;
instance uniform vec2 animation; // Simulation seconds, intensity of the current order.
varying vec3 rest_position;
varying float crystal;

void vertex() {
	rest_position = VERTEX;
	float t = animation.x;
	// Each hall is one mesh. Keep the crossbar and the edges sewn into the wall fixed.
	vec4 banner = tier == 1 ? vec4(-0.006,0.106,0.235,0.52) :
		(tier == 2 ? vec4(-0.037,0.085,0.271,0.51) : vec4(0.012,0.051,0.232,0.46));
	vec2 edge = abs(VERTEX.xz - banner.xz);
	float cloth = (1.0 - smoothstep(banner.y*0.83, banner.y, edge.x))
		* (1.0 - smoothstep(0.013, 0.032, edge.y))
		* smoothstep(0.24, 0.30, VERTEX.y) * (1.0 - smoothstep(0.31, banner.w, VERTEX.y));
	VERTEX.z += cloth * (0.012 + 0.010*sin(3.1*t + VERTEX.y*24.0 + VERTEX.x*13.0));

	crystal = 0.0;
	vec2 pivot = vec2(0.0);
	float angle = 0.0;
	if (tier == 2) {
		// The brass instrument sits on a narrow post beside the front steps.
		pivot = vec2(0.406,0.160);
		if (distance(VERTEX.xz,pivot) < 0.132 && VERTEX.y < 0.40) {
			angle = sin(t*0.79)*1.25*smoothstep(0.175,0.204,VERTEX.y);
			crystal = 1.0;
		} else if (VERTEX.y > 0.70 && distance(VERTEX.xz,vec2(0.106,-0.161)) < 0.070) {
			pivot = vec2(0.106,-0.161);
			angle = sin(t*1.1)*0.55*smoothstep(0.70,0.753,VERTEX.y);
			crystal = 1.0;
		}
	} else if (tier == 3) {
		pivot = vec2(0.071,-0.053);
		float radius = distance(VERTEX.xz,pivot);
		if (radius < 0.057 && VERTEX.y > 0.641) {
			// This gem is a disconnected island inside the crown.
			angle = -t*0.9;
			VERTEX.y += 0.011 + 0.010*sin(2.4*t);
			crystal = 1.0;
		} else if (radius < 0.18 && VERTEX.y > 0.69) {
			angle = 0.55*sin(t*0.64)*smoothstep(0.69,0.735,VERTEX.y);
		} else if (distance(VERTEX.xz, vec2(-0.31,0.037)) < 0.11 && VERTEX.y > 0.432) {
			pivot = vec2(-0.31,0.037);
			angle = 1.05*sin(t*0.88)*smoothstep(0.432,0.455,VERTEX.y);
		} else if (VERTEX.y < 0.225 && ((VERTEX.z > 0.275 && abs(VERTEX.x) > 0.17) || VERTEX.x > 0.418)) {
			crystal = 1.0;
		}
	}
	if (angle != 0.0) {
		float c = cos(angle);
		float s = sin(angle);
		mat2 spin = mat2(vec2(c,s),vec2(-s,c));
		VERTEX.xz = pivot + spin*(VERTEX.xz-pivot);
		NORMAL.xz = spin*NORMAL.xz;
		TANGENT.xz = spin*TANGENT.xz;
		BINORMAL.xz = spin*BINORMAL.xz;
	}
}

void fragment() {
	vec3 base = texture(albedo_map,UV).rgb;
	vec3 mr = texture(metal_roughness_map,UV).rgb;
	ALBEDO = base;
	NORMAL_MAP = texture(normal_map,UV).rgb;
	METALLIC = mr.b;
	ROUGHNESS = mr.g;
	float pulse = 0.85 + 0.15*sin(3.4*animation.x + 19.0*rest_position.y);
	float sapphire = crystal * smoothstep(0.08,0.50,base.b - base.r);
	float amber = smoothstep(0.60,0.96,base.r) * smoothstep(0.22,0.55,base.g)
		* (1.0 - smoothstep(0.38,0.51,rest_position.y)) * (1.0-smoothstep(0.18,0.5,base.b));
	EMISSION = pulse * (vec3(0.04,0.33,1.0)*sapphire*(0.48 + 1.22*animation.y)
		+ vec3(1.0,0.52,0.075)*amber*(0.50 + 0.64*animation.y));
}
