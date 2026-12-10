shader_type canvas_item;

uniform vec4 shadow_tint : source_color;
uniform vec4 light_tint : source_color;
uniform vec2 row_bounds = vec2(0.0, 0.2);

varying vec4 vertex_modulate;
void vertex() {
	vertex_modulate = COLOR;
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	if (textureSize(TEXTURE, 0).x > 8) {
		float local_y = clamp((UV.y - row_bounds.x) / (row_bounds.y - row_bounds.x), 0.0, 1.0);
		float diagonal = clamp(local_y * 0.73 + fract(UV.x * 5.0) * 0.27, 0.0, 1.0);
		vec3 hue = mix(light_tint.rgb, shadow_tint.rgb, smoothstep(0.08, 0.93, diagonal));
		float value = dot(paint.rgb, vec3(0.299, 0.587, 0.114));
		vec3 enamel = value * (0.32 + 1.8 * hue) + hue * (0.075 + 0.10 * diagonal);
		vec3 colored = mix(paint.rgb, enamel, 0.78);
		COLOR = vec4(mix(colored, mix(vec3(1.0), light_tint.rgb, 0.36), smoothstep(0.68, 0.98, value)*0.46), paint.a) * vertex_modulate;
	}
}
