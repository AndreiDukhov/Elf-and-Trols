// Vefects - Unity ParticleSystemRenderer for GPUParticles3D draw passes.
// Needs `render_mode skip_vertex_transform` in the including shader (VERTEX in = mesh vertex, out = view
// space: VERTEX = (VIEW_MATRIX * vec4(vfx_vertex(...), 1.0)).xyz) and the data written by
// SH_VFX_Particles_Shuriken.gdshader (MODEL_MATRIX = particle world matrix). Renderer settings that
// Unity keeps per particle system (not per material) are instance uniforms, set on each GPUParticles3D.
//
// Conventions measured in Unity 6 (single particle tests with a quadrant texture):
//   billboard (view): quad on the camera plane, positive rotation = clockwise, pivot in particle sizes
//              (x right, y up) rotated with the particle, flip mirrors the texture only.
//   billboard (world / local): the same quad in the particle's oriented frame (world axes / system axes).
//   stretched: the quad starts at the particle (head) and extends backwards along the velocity;
//              length = size y * length scale + speed * velocity scale, width = size x; texture U runs
//              head -> tail, texture V up points to cross(view, velocity); pivot x moves pivot.x * width
//              across, pivot y moves 2 * pivot.y * size y along the velocity; rotation is ignored.
//   horizontal: quad on the world XZ plane facing up. vertical: upright quad facing the camera. Both are
//              built like Unity does (see vfx_vh_corner): 1/sqrt(2) of the size, rotate then scale.
//   mesh: Unity mesh vertex = (-x, y, z) of the vertex Godot imports from the FBX (exact for every mesh
//         of the pack), so in Godot axes the mesh is rotated 180 degrees around Y; pivot in mesh units *
//         size; flip mirrors mesh axes.

/** 0 billboard, 1 stretched, 2 horizontal, 3 vertical, 4 mesh (Unity ParticleSystemRenderMode). */
instance uniform int vfx_render_mode = 0;
/** 0 view, 1 world, 2 local, 3 facing (Unity ParticleSystemRenderSpace). */
instance uniform int vfx_render_alignment = 0;
/** Unity renderer pivot (particle sizes, Unity axes; mesh mode: pivot * mesh bounds size, z negated). */
instance uniform vec3 vfx_pivot = vec3(0.0);
/** Texture sheet tiles of the particle system (1x1 when the module is off). */
instance uniform ivec2 vfx_tiles = ivec2(1, 1);
/** Unity Min / Max Particle Size (fraction of the viewport height). */
instance uniform vec2 vfx_particle_size_limits = vec2(0.0, 100.0);
/** Mesh render mode with several meshes: number of meshes (draw pass i draws mesh i, tagged in its UV2.x). */
instance uniform int vfx_mesh_count = 1;

vec3 vfx_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// Sample a texture with a Unity UV (origin bottom-left). A macro, because Godot does not allow one
// sampler parameter to receive textures with different repeat/filter hints.
#define VFX_TEX(tex, uv_unity) texture(tex, vec2((uv_unity).x, 1.0 - (uv_unity).y))

float vfx_size_clamp(float size, vec3 center, mat4 inv_view, mat4 proj) {
	float depth = max(abs(dot(center - inv_view[3].xyz, inv_view[2].xyz)), 1e-4);
	float frac = size * abs(proj[1][1]) / (2.0 * depth);
	if (proj[3][3] != 0.0) {
		frac = size * abs(proj[1][1]) * 0.5;
	}
	if (frac > vfx_particle_size_limits.y) {
		return vfx_particle_size_limits.y / frac;
	} else if (frac < vfx_particle_size_limits.x && frac > 0.0) {
		return vfx_particle_size_limits.x / frac;
	}
	return 1.0;
}

/** Horizontal / vertical billboard corner in particle sizes, as Unity builds it (measured): the corners lie at
 *  45 + k * 90 - rotation degrees with radius 0.5 (so the quad is 1/sqrt(2) of the size) and the pivot moves
 *  (pivot.x * cos(rotation + 45 deg), pivot.y * sin(rotation + 45 deg)). Sizes are applied afterwards (a rotated non-square quad is sheared). */
vec2 vfx_vh_corner(vec2 quad_uv, float rot) {
	vec2 c = vec2(quad_uv.x - 0.5, 0.5 - quad_uv.y);
	float base = atan(c.y, c.x);
	float phi = base - rot;
	return vec2(cos(phi), sin(phi)) * 0.5 + vfx_pivot.xy * vec2(cos(rot + PI * 0.25), sin(rot + PI * 0.25));
}

/** Builds the particle geometry in world space from the mesh-space VERTEX / UV of the draw pass.
 *  uv_out: atlas UV in Unity convention (origin bottom-left), i.e. Unity's TEXCOORD0.xy.
 *  streams_out: the two custom vertex stream values the materials read (CUSTOM.z / CUSTOM.w of the process
 *  shader: Unity TEXCOORD0.z and TEXCOORD1.x in this pack). */
vec3 vfx_vertex(vec3 vertex, vec2 quad_uv, vec2 uv2, mat4 model, mat4 inv_view, mat4 proj, vec4 custom, out vec2 uv_out, out vec2 streams_out) {
	vec3 center = model[3].xyz;
	float sx = length(model[0].xyz);
	float sy = length(model[1].xyz);

	int code = int(custom.y + 0.5);
	int frame = code % 1024;
	bool flip_u = ((code / 1024) & 1) == 1;
	bool flip_v = ((code / 2048) & 1) == 1;
	bool flip_z = ((code / 4096) & 1) == 1;
	int mesh_index = code / 8192;
	streams_out = custom.zw;
	uv_out = vec2(0.0);

	if (sx <= 0.0 || sy <= 0.0 || (vfx_mesh_count > 1 && mesh_index != int(uv2.x + 0.5))) {
		return center;
	}

	vec3 world;
	vec2 tuv = vec2(quad_uv.x, 1.0 - quad_uv.y);
	vec3 cam_right = inv_view[0].xyz;
	vec3 cam_up = inv_view[1].xyz;
	vec3 cam_back = inv_view[2].xyz;
	if (vfx_render_mode == 4) {
		// Mesh: Godot mesh -> Unity mesh (-x, y, z), flip, pivot (Unity axes), then Unity -> Godot (x, y, -z).
		vec3 v = vec3(-vertex.x, vertex.y, vertex.z);
		if (flip_u) {
			v.x = -v.x;
		}
		if (flip_v) {
			v.y = -v.y;
		}
		if (flip_z) {
			v.z = -v.z;
		}
		// Mesh pivot: Unity measures it in mesh bounds and z points the other way; the scenes pass
		// pivot * bounds size (z negated) in Unity axes, scaled by the particle size here.
		v += vfx_pivot;
		v.z = -v.z;
		vec3 local = mat3(model) * v;
		if (vfx_render_alignment == 0) {
			world = center + mat3(cam_right, cam_up, cam_back) * local;
		} else {
			world = center + local;
		}
		// Mesh UVs are not flipped by the renderer flip.
		flip_u = false;
		flip_v = false;
	} else if (vfx_render_mode == 1) {
		vec3 d = model[1].xyz / sy;
		vec3 view = center - inv_view[3].xyz;
		if (proj[3][3] != 0.0) {
			view = -cam_back;
		}
		vec3 side_dir = cross(view, d);
		float side_len = length(side_dir);
		side_dir = side_len > 1e-8 ? side_dir / side_len : cam_right;
		float size_y = length(model[2].xyz);
		float along = quad_uv.x;
		float across = 1.0 - quad_uv.y;
		world = center + d * (2.0 * vfx_pivot.y * size_y - along * sy) + side_dir * ((across - 0.5) + vfx_pivot.x) * sx;
		tuv = vec2(along, across);
	} else if (vfx_render_mode == 2) {
		// Horizontal billboard: MODEL basis = world X * size x, world Z * size y (quad on the XZ plane).
		vec2 c = vfx_vh_corner(quad_uv, custom.x);
		world = center + mat3(model) * vec3(c, 0.0);
	} else if (vfx_render_mode == 0 && (vfx_render_alignment == 1 || vfx_render_alignment == 2)) {
		// Oriented quad (Unity local XY plane, facing -Z unity = +Z godot).
		vec2 c = vec2(quad_uv.x - 0.5, 0.5 - quad_uv.y) + vfx_pivot.xy;
		world = center + mat3(model) * vec3(c, 0.0);
	} else {
		vec3 ax = cam_right;
		vec3 ay = cam_up;
		if (vfx_render_mode == 3) {
			// Vertical billboard: upright, facing the camera around the world Y axis.
			vec3 f = vec3(cam_back.x, 0.0, cam_back.z);
			f = length(f) > 1e-6 ? normalize(f) : vec3(0.0, 0.0, 1.0);
			ay = vec3(0.0, 1.0, 0.0);
			ax = normalize(cross(ay, f));
		}
		float k = vfx_size_clamp(max(sx, sy), center, inv_view, proj);
		float rot = custom.x;
		vec2 rc;
		if (vfx_render_mode == 3) {
			rc = vfx_vh_corner(quad_uv, rot) * vec2(sx, sy) * k;
		} else {
			vec2 corner = (vec2(quad_uv.x - 0.5, 0.5 - quad_uv.y) + vfx_pivot.xy) * vec2(sx, sy) * k;
			float cr = cos(rot);
			float sr = sin(rot);
			rc = vec2(corner.x * cr + corner.y * sr, -corner.x * sr + corner.y * cr);
		}
		world = center + ax * rc.x + ay * rc.y;
	}
	if (flip_u) {
		tuv.x = 1.0 - tuv.x;
	}
	if (flip_v) {
		tuv.y = 1.0 - tuv.y;
	}
	int tx = max(vfx_tiles.x, 1);
	int ty = max(vfx_tiles.y, 1);
	int col = frame % tx;
	int row = frame / tx;
	uv_out = vec2((float(col) + tuv.x) / float(tx), (float(ty - row - 1) + tuv.y) / float(ty));
	return world;
}
