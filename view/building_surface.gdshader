shader_type spatial;

uniform vec4 surface_tint : source_color;
uniform int surface_kind;
uniform sampler2D swatch : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(local_normal));
	vec2 uv = n.x > n.z ? vec2(local_point.z,-local_point.y) : vec2(local_point.x,-local_point.y);
	if (n.y > max(n.x,n.z)) {
		uv = vec2(local_point.z,local_point.x);
	}
	float periods = surface_kind == 0 ? 1.12 : (surface_kind == 2 ? 1.47 : 1.78);
	uv *= periods;
	vec3 scan = texture(swatch,uv).rgb;
	vec3 reference = surface_kind == 1 ? vec3(0.21,0.16,0.12) :
		(surface_kind == 2 ? vec3(0.14,0.125,0.12) : vec3(0.34,0.31,0.27));
	vec3 dye = clamp(pow(max(surface_tint.rgb,vec3(0.005))/reference,vec3(0.55)),vec3(0.33),vec3(2.2));
	ALBEDO = scan * mix(vec3(1.0),dye,surface_kind == 3 ? 0.87 : 0.64);
	float grain = dot(scan,vec3(0.30,0.59,0.11));
	ROUGHNESS = clamp((surface_kind == 4 ? 0.53 : (surface_kind == 2 ? 0.73 : 0.89)) + (0.25-grain)*0.20,0.25,1.0);
	METALLIC = surface_kind == 4 ? 0.72 : 0.0;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 tx = dFdx(uv), ty = dFdy(uv);
	vec3 t = cross(dy,NORMAL)*tx.x + cross(NORMAL,dx)*ty.x;
	vec3 b = cross(dy,NORMAL)*tx.y + cross(NORMAL,dx)*ty.y;
	float inv = inversesqrt(max(max(dot(t,t),dot(b,b)),1e-10));
	vec2 xy = (texture(relief,uv).xy*2.0-1.0) * (surface_kind == 3 ? 0.29 : 0.62);
	NORMAL = normalize(NORMAL + (t*xy.x-b*xy.y)*inv);
}
