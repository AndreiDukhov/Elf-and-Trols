// Vefects - port of the Amplify shader "SH_Vefects_VFX_URP_Particles_Erosion_01" (URP Unlit, Forward pass).
// Render state of every material of the pack: Blend SrcAlpha OneMinusSrcAlpha, Cull Back, ZWrite Off, ZTest Less.
// Custom vertex streams (Position, Normal, Color, UV, Custom1.xyzw): TEXCOORD1.x = Custom1.z is the erosion
// (CUSTOM.w of the process shader, second stream value); TEXCOORD1.zw are not filled by any stream, so they hold
// the input assembler default (0, 1) and offset the Mask Move texture by (0, 1).
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, fog_disabled, shadows_disabled, skip_vertex_transform;

#include "res://view/town_hall/fire/Shaders/VFX_Unity_Common.gdshaderinc"

uniform sampler2D noise_01_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_02_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_move_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Linear (the scenes convert Unity's sRGB material color). */
uniform vec4 color = vec4(1.0, 1.0, 1.0, 0.0);
uniform sampler2D noise_distortion_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 noise_01_scale = vec2(0.8, 0.8);
uniform vec2 noise_02_scale = vec2(1.0, 1.0);
uniform vec2 noise_distortion_scale = vec2(1.0, 1.0);
uniform vec2 noise_01_speed = vec2(0.5, 0.5);
uniform vec2 noise_02_speed = vec2(-0.2, 0.4);
uniform vec2 mask_move_scale = vec2(1.0, 1.0);
uniform vec2 mask_scale = vec2(1.0, 1.0);
uniform vec2 mask_offset = vec2(0.0, 0.0);
uniform vec2 noise_distortion_speed = vec2(0.2, 0.25);
uniform float mask_multiply = 1.0;
uniform float mask_move_multiply = 1.0;
uniform float noises_multiply = 1.0;
uniform float mask_power = 1.0;
uniform float noises_power = 1.0;
uniform float mask_move_power = 1.0;
/** Unity _Distortion. */
uniform float distortion_amount = 1.0;
uniform float distortion_intensity = 0.0;
uniform float opacity_boost = 5.0;
uniform float depth_fade = 1.0;
uniform float emission_intensity = 1.0;
uniform float wind_speed = 1.0;
uniform float mask_speed = 0.0;
uniform float dissolve = 0.0;

void fragment() {
	vec2 uv = vfx_uv;
	vec4 vc = vec4(vfx_srgb_to_linear(COLOR.rgb), COLOR.a);
	float t1x = vfx_streams.y;
	vec2 t1zw = vec2(0.0, 1.0);

	float wind = wind_speed * TIME;
	vec2 panner26 = wind * noise_distortion_speed + uv * noise_distortion_scale;
	float distortion39 = VFX_TEX(noise_distortion_texture, panner26).r * 0.1 * distortion_amount;
	vec2 panner57 = wind * vec2(mask_speed, 0.0) + (uv * mask_scale + mask_offset);
	vec2 tc58 = uv * mask_move_scale;
	vec2 panner53 = wind * noise_01_speed + uv * noise_01_scale;
	vec2 panner51 = wind * noise_02_speed + uv * noise_02_scale;
	float n1 = VFX_TEX(noise_01_texture, distortion39 + panner53).r;
	float n2 = VFX_TEX(noise_02_texture, distortion39 + panner51).r;
	float noises85 = clamp(vfx_pow(n1 * n2, noises_power) * noises_multiply, 0.0, 1.0);
	float mask = clamp(vfx_pow(VFX_TEX(mask_texture, distortion39 * distortion_intensity + panner57).r, mask_power) * mask_multiply, 0.0, 1.0);
	float move = clamp(vfx_pow(VFX_TEX(mask_move_texture, tc58 + t1zw).r, mask_move_power) * mask_move_multiply, 0.0, 1.0);
	float t120 = clamp(clamp(mask * move, 0.0, 1.0) * noises85, 0.0, 1.0);

	float df = vfx_depth_fade(depth_texture, SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, depth_fade);
	vec4 col = color * vc * t120 * emission_intensity;
	ALBEDO = col.rgb;
	float op = clamp(clamp(t120 * opacity_boost, 0.0, 1.0) - (t1x + dissolve), 0.0, 1.0);
	ALPHA = clamp(vc.a * clamp(op * df, 0.0, 1.0), 0.0, 1.0);
}
