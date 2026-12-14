shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec2 animation;
instance uniform vec4 tint : source_color;
varying float strength;
varying float halo;

void vertex() {
	float t = animation.x;
	float power = animation.y;
	float id = UV2.x;
	halo = 1.0-step(0.5,id);
	float cycle = fract(t*(0.39+0.19*fract(id*0.73)) + id*0.618);
	float angle = t*1.6 + id*2.4;
	float radius = (0.32 + 0.53*fract(id*0.37)) * (1.0-0.44*cycle);
	vec3 path = vec3(cos(angle)*radius,cycle*1.95-0.35,sin(angle)*radius);
	float size = mix(0.042,0.11,fract(id*0.777));
	strength = sin(PI*cycle) * (0.35 + power) * (1.0 - smoothstep(4.0,6.0,id-10.0*power));
	if (halo > 0.5) {
		path = vec3(0.0);
		size = 1.52;
		strength = (0.17+0.42*power)*(0.88+0.12*sin(t*3.4));
		strength *= tint.a;
	}
	vec4 center = MODELVIEW_MATRIX*vec4(path,1.0);
	center.xy += VERTEX.xy * size * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX*center;
}

void fragment() {
	vec2 p = abs(UV*2.0-1.0);
	float falloff = max(0.0,1.0-dot(p,p));
	float star = max(0.0,1.0-p.x-p.y) + 0.7*pow(falloff,4.0);
	ALBEDO = mix(tint.rgb+vec3(0.35),tint.rgb,halo);
	ALPHA = strength*mix(star,pow(falloff,3.0),halo);
}
