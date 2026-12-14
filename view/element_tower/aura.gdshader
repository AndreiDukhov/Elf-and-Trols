shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
instance uniform float pulse;
uniform bool frozen;
uniform vec3 tint;
varying float strength;
varying float halo;

void vertex() {
	float t = TIME + MODEL_MATRIX[3].x*0.37 + MODEL_MATRIX[3].z*0.16;
	float id = UV2.x;
	halo = 1.0-step(0.5,id);
	float seed = fract(id*0.618);
	float age = fract(t*(0.66+0.49*fract(id*0.35))+seed);
	float angle = t*1.7 + id*2.39;
	float orbit = (0.32+0.56*fract(id*0.77))*(1.0+age*0.24);
	vec3 path = vec3(cos(angle)*orbit,age*(frozen ? 1.72 : 2.45)-0.25, sin(angle)*orbit);
	path.x += age*age*0.54;
	float size = mix(0.032,0.082,fract(id*0.72));
	strength = sin(PI*age)*(0.72+pulse);
	if (halo>0.5) {
		path = vec3(0.0);
		size = 1.92;
		strength = (0.34+pulse*0.43)*(0.87+0.13*sin(t*5.0));
	}
	vec4 pos = MODELVIEW_MATRIX*vec4(path,1.0);
	pos.xy += VERTEX.xy*size*length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX*pos;
}

void fragment() {
	vec2 p = abs(UV*2.0-1.0);
	float falloff = max(0.0,1.0-dot(p,p));
	float star = max(0.0,1.0-p.x-p.y) + 0.7*pow(falloff,4.0);
	ALBEDO = mix(tint+vec3(0.69,0.48,0.07),tint,halo);
	ALPHA = strength*mix(star,pow(falloff,3.0),halo);
}
