shader_type canvas_item;
render_mode unshaded;

// Each state samples the bevels and unlettered metal from the supplied title art.
uniform float highlight : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.0;
uniform vec4 icon_region;
uniform bool show_icon = true;
uniform bool version_plate = false;
const vec2 ATLAS_SIZE = vec2(1672.0, 941.0);

vec3 plate(sampler2D atlas, vec2 p, bool gold) {
	float left = gold ? 74.0 : 78.0;
	float right = gold ? 515.0 : 513.0;
	float x;
	if (p.x < 0.1) {
		x = left + p.x * 438.0;
	} else if (p.x > 0.90) {
		x = right - (1.0 - p.x) * 438.0;
	} else {
		x = mix(gold ? 382.0 : 411.0, gold ? 435.0 : 464.0, (p.x - 0.1) / 0.8);
	}
	float y = gold ? mix(327.0, 405.0, p.y) : mix(503.0, 576.0, p.y);
	return texture(atlas, vec2(x, y) / ATLAS_SIZE).rgb;
}

void fragment() {
	vec2 p = (UV - vec2(0.017, 0.060)) / vec2(0.966, 0.880);
	float bevel = abs(p.y - 0.5) * 0.115;
	float edge = min(min(p.x - bevel, 1.0 - p.x - bevel) * 5.7, min(p.y, 1.0 - p.y));
	float coverage = smoothstep(-0.005, 0.008, edge);
	float glow = exp(-max(0.0, -edge) * 29.0) * highlight * 0.67;
	vec3 metal = mix(plate(TEXTURE, p, false), plate(TEXTURE, p, true), highlight);
	if (version_plate) {
		// Keep the carved ends of the version plaque and sample its clean inset behind live text.
		float x = p.x < 0.13 ? 1466.0 + p.x * 178.0 : (p.x > 0.87 ? 1648.0 - (1.0-p.x)*178.0 : 1490.0);
		metal = texture(TEXTURE, vec2(x, mix(862.0, 907.0, p.y)) / ATLAS_SIZE).rgb;
	}
	vec2 local = (p - vec2(0.102, 0.17)) / vec2(0.121, 0.66);
	if (show_icon && all(greaterThanEqual(local, vec2(0.0))) && all(lessThanEqual(local, vec2(1.0)))) {
		vec3 sample_color = texture(TEXTURE, (icon_region.xy + local * icon_region.zw) / ATLAS_SIZE).rgb;
		float mask = smoothstep(0.31, 0.58, sample_color.g);
		metal = mix(metal, mix(sample_color, vec3(1.0, 0.82, 0.39), highlight * 0.5), mask);
	}
	COLOR = vec4(mix(vec3(1.0, 0.49, 0.04), metal * brightness, coverage), max(coverage, glow));
}
