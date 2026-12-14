shader_type spatial;
render_mode cull_disabled;
instance uniform float turn;

void vertex() {
	// Curl at the spine first, then let the outer edge catch up.
	float bend = sin(turn*PI);
	float angle = 0.12 + turn*(PI-0.24) - bend*UV.x*0.64;
	float length_along = UV.x * 0.96;
	VERTEX.xy = length_along*vec2(cos(angle),sin(angle));
	NORMAL = vec3(-sin(angle),cos(angle),0.0);
}

void fragment() {
	float ink = step(0.15, UV.x) * step(UV.x,0.83) * step(0.12,UV.y) * step(UV.y,0.88);
	ink *= smoothstep(0.47,0.73,fract(UV.y*10.0+sin(UV.x*33.0)*0.075));
	ALBEDO = mix(vec3(0.92,0.72,0.40),vec3(0.18,0.055,0.013),ink);
	EMISSION = vec3(0.35,0.18,0.04);
}
