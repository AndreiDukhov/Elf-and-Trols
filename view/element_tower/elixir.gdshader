shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform bool poison;
uniform bool faceted;
uniform bool glyph;
instance uniform float pulse;
varying vec3 local;
varying float phase;

void vertex() {
	local = VERTEX;
	phase = TIME + dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.62));
}

// Each column of glass has a different rate of rising bubbles.
float bubbles(vec2 uv) {
	vec2 cell = uv * 24.0;
	float seed = fract(sin(floor(cell.x) * 52.3) * 73.1);
	cell.y -= phase * (1.1 + 1.8 * seed) + seed * 12.0;
	float d = length(fract(cell) - vec2(0.5 + 0.15*sin(phase*3.0+seed),0.5));
	float radius = 0.07 + 0.16 * seed;
	return (1.0-smoothstep(0.0,0.07,abs(d-radius))) * smoothstep(0.24,0.58,seed);
}

void fragment() {
	vec2 p = vec2(local.x + local.z,local.y);
	float flow = texture(noise_map, p*1.82 - vec2(0.06,0.32)*phase).r;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),2.2);
	float wave = sin(phase*3.7 - local.y*26.0 + flow*4.4);
	vec3 color;
	if (poison) {
		float heat = clamp(0.11+0.65*flow+0.21*wave+0.14*rim,0.0,1.0);
		color = mix(vec3(0.026,0.18,0.001),vec3(0.44,1.06,0.001),heat*heat);
		color += vec3(0.75,1.0,0.07)*(bubbles(p)*0.52+0.45*rim);
	} else if (glyph) {
		color = vec3(1.05,0.35,2.1)*(1.12+0.35*wave);
	} else if (faceted) {
		float d = min(min(UV.x, UV.y), 1.0-UV.x-UV.y);
		float edge = 1.0-smoothstep(0.0,0.009+fwidth(d)*0.22,abs(d));
		float facet = clamp(0.34+0.27*dot(NORMAL,vec3(-0.45,0.80,0.36))+0.29*flow+0.12*wave,0.0,1.0);
		float core = pow(max(0.0,1.0-abs(local.y*5.0)),2.0);
		color = mix(vec3(0.05,0.005,0.34),vec3(0.47,0.047,1.8),facet*facet);
		color += vec3(0.52,0.19,0.64)*core*flow;
		color = mix(color,vec3(1.54,0.96,2.2),min(1.0,edge+rim*0.72));
	} else {
		float stream = 0.5+0.5*sin(phase*3.2+p.x*49.0-local.y*34.0+flow*8.0);
		color = mix(vec3(0.083,0.004,0.24),vec3(0.29,0.019,1.06),stream);
		color += vec3(0.52,0.21,1.0)*(pow(stream,8.0)+rim)*0.78;
	}
	ALBEDO = color*0.42;
	ROUGHNESS = 0.17;
	EMISSION = color*(0.95+1.54*pulse);
}
