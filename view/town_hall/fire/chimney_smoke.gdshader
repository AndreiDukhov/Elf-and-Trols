shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D smoke_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 smoke_tint : source_color = vec3(0.67, 0.65, 0.62);
varying float age;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	float angle = INSTANCE_CUSTOM.x + age * 0.5;
	vec2 axes = vec2(cos(angle), sin(angle));
	VERTEX.xy = mat2(axes, vec2(-axes.y, axes.x)) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float density = smoothstep(0.04, 0.69, texture(smoke_mask, UV).r);
	float fade = smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.35, 1.0, age));
	ALBEDO = smoke_tint;
	ALPHA = density * fade * 0.46;
}
