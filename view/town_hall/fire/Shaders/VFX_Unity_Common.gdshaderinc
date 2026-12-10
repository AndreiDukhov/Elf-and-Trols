// Vefects - helpers shared by the ports of the Amplify shaders of Free Fire VFX (URP, Forward pass).
// Unity renders in Linear space: sRGB textures are linearized (source_color), the material colors are written
// already linear by the scenes (Unity converts non-HDR colors to linear when it uploads them), and the particle
// vertex color is linearized like Unity's "Apply Active Color Space". Empty texture slots sample white, like
// Unity's "white" default. All UVs are in Unity convention (origin bottom-left), sampled through VFX_TEX().

#include "res://view/town_hall/fire/Shaders/VFX_Shuriken_Render.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying vec2 vfx_uv;
varying vec2 vfx_streams;

void vertex() {
	vec2 uv_unity;
	vec2 streams;
	vec3 world = vfx_vertex(VERTEX, UV, UV2, MODEL_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, INSTANCE_CUSTOM, uv_unity, streams);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	vfx_uv = uv_unity;
	vfx_streams = streams;
}

/** Amplify "Depth Fade" (soft particles): saturate((scene eye depth - fragment eye depth) / distance), eye depths
 *  like Unity's LinearEyeDepth. HLSL saturate(x / 0) semantics. */
float vfx_depth_fade(sampler2D depth_tex, vec2 screen_uv, vec3 view_vertex, mat4 inv_proj, float distance) {
	float scene_z = texture(depth_tex, screen_uv).r;
	vec4 scene_view = inv_proj * vec4(screen_uv * 2.0 - 1.0, scene_z, 1.0);
	float scene_depth = -scene_view.z / scene_view.w;
	float d = scene_depth - (-view_vertex.z);
	if (distance == 0.0) {
		return d > 0.0 ? 1.0 : 0.0;
	}
	return clamp(d / distance, 0.0, 1.0);
}

/** HLSL pow (exp2(y * log2(x))): 0 for x == 0 and y > 0, defined for every non negative x. */
float vfx_pow(float x, float y) {
	return x <= 0.0 ? (y > 0.0 ? 0.0 : 1.0) : pow(x, y);
}
