shader_type spatial;

uniform vec4 tint : source_color;
varying vec3 local_point;
void vertex() { local_point = VERTEX; }

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(n,NORMAL)<0.0) { n=-n; }
	NORMAL = n;
	float rim = pow(1.0-clamp(dot(n,VIEW),0.0,1.0),2.6);
	float planes = sin(dot(local_point,vec3(29.0,43.0,-17.0))+sin(local_point.y*23.0)*1.3);
	float inclusion = smoothstep(0.84,1.0,planes);
	vec3 deep = pow(tint.rgb,vec3(1.65))*0.55;
	ALBEDO = mix(deep,tint.rgb*0.96,0.21+0.57*rim+0.14*inclusion);
	ROUGHNESS = 0.15+0.16*inclusion;
	SPECULAR = 0.83;
	CLEARCOAT = 0.83;
	CLEARCOAT_ROUGHNESS = 0.12;
	EMISSION = tint.rgb*(0.022+rim*0.09);
}
