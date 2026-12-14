shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
instance uniform float pulse;
varying vec3 local;

void vertex() {
	local = VERTEX;
	VERTEX.y += 0.012*sin(6.0*atan(VERTEX.x,VERTEX.z)+TIME*3.0);
}

void fragment() {
	float angle = atan(local.x,local.z);
	float streak = fract(angle/PI - TIME*0.74);
	float core = pow(max(0.0,1.0-abs(local.y)*60.0),4.0);
	ALBEDO = vec3(0.34,0.013,1.0) + vec3(0.68,0.27,0.86)*core;
	ALPHA = (0.25+core)*(0.18+streak*streak+0.61*pulse);
}
