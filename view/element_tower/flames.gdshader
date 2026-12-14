shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
instance uniform float pulse;
varying float phase;
varying vec3 entry;
varying vec3 direction;

void vertex() {
	phase = TIME + dot(MODEL_MATRIX[3].xz, vec2(0.61,0.17));
	entry = VERTEX;
	mat4 camera = inverse(MODELVIEW_MATRIX);
	direction = PROJECTION_MATRIX[3].w > 0.5 ? -camera[2].xyz : VERTEX-camera[3].xyz;
}

void fragment() {
	// Integrate a short column of turbulent gas inside the brazier volume.
	vec3 dir = normalize(direction);
	vec3 far_plane = (mix(vec3(-0.5), vec3(0.5), step(vec3(0.0),dir))-entry)
		/ (dir + mix(vec3(-0.00001), vec3(0.00001), step(vec3(0.0),dir)));
	float stride = max(0.0,min(min(far_plane.x,far_plane.y),far_plane.z))/10.0;
	float heat = 0.0;
	for (int i = 0; i < 10; i++) {
		vec3 p = entry + dir * (float(i)+0.5)*stride;
		float y = (p.y+0.5)/(1.0+0.13*pulse);
		vec2 wind = vec2(p.x*0.68+p.z*0.23,y*0.61-phase*0.89);
		float eddy = textureLod(noise_map,wind,0.0).r - 0.5;
		float detail = textureLod(noise_map,vec2(p.z*0.93-p.x*0.73,y*1.11-phase*1.26)+eddy*0.13,0.0).r - 0.5;
		vec2 cross_section = p.xz - y*vec2(0.14+0.29*eddy,0.10*detail);
		float radial = 2.0*length(cross_section);
		float density = 0.88 - radial*1.05 - y*1.08 + eddy*0.69 + detail*0.44;
		heat += max(0.0,density) * smoothstep(0.0,0.12,y) * (1.0-smoothstep(0.79,1.0,p.y+0.5))
			* (1.0-smoothstep(0.76,1.0,radial)) * stride;
	}
	heat *= 4.0;
	vec3 flame = mix(vec3(1.0,0.022,0.001),vec3(1.0,0.32,0.002),smoothstep(0.01,0.42,heat));
	flame = mix(flame, vec3(1.0,0.93,0.23),smoothstep(0.33,1.04,heat));
	ALBEDO = flame*(1.22+min(heat,1.0)*0.65+pulse);
	ALPHA = smoothstep(0.0,0.14,heat);
}
