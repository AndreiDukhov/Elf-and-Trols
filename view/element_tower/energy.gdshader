shader_type spatial;
render_mode cull_disabled;

// The windows, glass vessels and facets share the same pulse at the moment of a shot.
uniform bool frozen;
uniform bool faceted;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
instance uniform float pulse;
varying vec3 local;
varying float phase;

void vertex() {
	local = VERTEX;
	phase = TIME + dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.62));
}

void fragment() {
	vec2 p = vec2(local.x + local.z,local.y);
	float flow = texture(noise_map, p*1.76 - vec2(0.07,0.44)*phase).r;
	float glint = pow(1.0 - clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),2.2);
	float wave = sin(phase*4.4 + local.y*26.0 + flow*4.0);
	vec3 color;
	float power;
	if (frozen) {
		float rim = glint;
		if (faceted) {
			float d = min(min(UV.x, UV.y), 1.0-UV.x-UV.y);
			// Crystals have barycentric UVs. The inner column has a regular cylindrical UV.
			float edge = 1.0-smoothstep(0.0,0.013+fwidth(d)*0.34,abs(d));
			rim += edge * step(-0.02,d);
		}
		float facet = clamp(0.34+0.27*dot(NORMAL,vec3(-0.32,0.84,0.36))+0.24*flow+0.11*wave,0.0,1.0);
		color = mix(vec3(0.003,0.035,0.68),vec3(0.003,0.69,1.0),facet*facet);
		color = mix(color,vec3(0.70,0.99,1.0),min(1.0,rim));
		power = 0.67+rim*0.52+0.18*wave;
	} else {
		float hot = clamp(0.12 + 0.54*flow + 0.24*wave + 0.19*glint,0.0,1.0);
		color = mix(vec3(1.0,0.047,0.001),vec3(1.0,0.84,0.045),hot);
		power = 1.37+0.43*wave+glint;
	}
	ALBEDO = color*0.46;
	ROUGHNESS = 0.22;
	EMISSION = color*(power+1.32*pulse);
}
