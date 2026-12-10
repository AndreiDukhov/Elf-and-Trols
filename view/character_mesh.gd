extends RefCounted

const Geometry := preload("res://view/model_geometry.gd")
const Surface := preload("res://view/model_surface.gd")
const FACE_SHADER := preload("res://view/face_surface.gdshader")
const HUMAN := preload("res://view/art/human_face.jpg")
const TROLL := preload("res://view/art/troll_face.jpg")
# Height, half-width, half-depth and center offset. Coordinates are normalized
# so the same profiles fit the match rigs and the rotating customization preview.
const SKULL := [Vector4(0.50,0.008,0.008,0.06),Vector4(0.46,0.30,0.33,0.05),
	Vector4(0.39,0.435,0.45,0.025),Vector4(0.29,0.492,0.505,0.009),Vector4(0.20,0.502,0.53,0.005),
	Vector4(0.155,0.50,0.48,0.005),Vector4(0.09,0.495,0.475,0.008),Vector4(0.02,0.50,0.49,0.01),
	Vector4(-0.035,0.48,0.50,0.015),Vector4(-0.09,0.465,0.47,0.016),Vector4(-0.17,0.44,0.49,-0.002),
	Vector4(-0.23,0.43,0.46,-0.013),Vector4(-0.30,0.414,0.435,-0.029),Vector4(-0.38,0.35,0.39,-0.049),
	Vector4(-0.455,0.225,0.29,-0.092),Vector4(-0.50,0.04,0.075,-0.12)]
const JERKIN := [Vector4(0.50,0.20,0.27,0.005),Vector4(0.42,0.43,0.39,0.016),
	Vector4(0.28,0.50,0.48,0.027),Vector4(0.05,0.47,0.50,0.03),Vector4(-0.17,0.38,0.435,0.03),
	Vector4(-0.34,0.36,0.41,0.025),Vector4(-0.50,0.415,0.445,0.02)]
const CUFF := [Vector4(0.50,0.33,0.40,0),Vector4(0.42,0.44,0.46,0),Vector4(0.22,0.51,0.49,-0.025),
	Vector4(-0.06,0.47,0.45,0),Vector4(-0.36,0.32,0.34,0.035),Vector4(-0.50,0.30,0.32,0.04)]
const BOOT := [Vector4(0.50,0.34,0.31,0.12),Vector4(0.39,0.42,0.35,0.12),Vector4(0.14,0.36,0.33,0.10),
	Vector4(-0.12,0.35,0.34,0.08),Vector4(-0.29,0.46,0.49,-0.03),Vector4(-0.40,0.49,0.54,-0.06),
	Vector4(-0.50,0.48,0.53,-0.06)]
const SKIRT := [Vector4(0.50,0.36,0.40,0),Vector4(0.41,0.37,0.42,0),Vector4(0.10,0.43,0.46,0.02),
	Vector4(-0.29,0.49,0.49,0.035),Vector4(-0.50,0.52,0.50,0.04)]
static var _faces: Dictionary = {}

static func skin_surface(part: MeshInstance3D, skin: Color, troll: bool) -> void:
	var mat := part.material_override as StandardMaterial3D
	mat.albedo_texture = preload("res://view/art/troll_skin.jpg") if troll else preload("res://view/art/human_skin.jpg")
	var base := Color("#91a06a") if troll else Color("#d8b293")
	mat.albedo_color = Color(minf(1.0,skin.r/base.r), minf(1.0,skin.g/base.g), minf(1.0,skin.b/base.b))
	mat.roughness = 0.72


static func piece(parent: Node3D, at: Vector3, axes: Vector3, shape: String, tint: Color, finish: Surface.Finish) -> MeshInstance3D:
	var rows: Array
	match shape:
		"jerkin": rows = JERKIN
		"skirt": rows = SKIRT
		"boot": rows = BOOT
		_: rows = CUFF
	var node := MeshInstance3D.new()
	node.mesh = Geometry.profile(shape, rows, false, 0.09 if shape == "skirt" else 0.023)
	node.scale = axes
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	node.material_override = material
	if finish != Surface.Finish.PLAIN:
		Surface.paint(node, finish)
	parent.add_child(node)
	return node

static func face(parent: Node3D, axes: Vector3, skin: Color, troll: bool, iris: Color = Color.TRANSPARENT) -> void:
	var node := MeshInstance3D.new()
	node.name = "Face"
	node.mesh = Geometry.profile("head", SKULL, true)
	node.scale = axes
	var key := "%s%s%d" % [skin.to_html(), iris.to_html(),int(troll)]
	if not _faces.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = FACE_SHADER
		mat.set_shader_parameter("face_color", TROLL if troll else HUMAN)
		var reference := Color("#91a06a") if troll else Color("#d8b293")
		var tint := skin.srgb_to_linear()
		var base := reference.srgb_to_linear()
		mat.set_shader_parameter("skin_multiplier", Vector3(tint.r/base.r, tint.g/base.g, tint.b/base.b))
		mat.set_shader_parameter("custom_iris", iris.a > 0.5)
		mat.set_shader_parameter("iris_tint", iris)
		_faces[key] = mat
	node.material_override = _faces[key]
	parent.add_child(node)


static func hair_cap(parent: Node3D, axes: Vector3, tint: Color) -> void:
	# The hairline falls behind the ears and covers the occiput at the nape.
	const STEPS := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(6):
		for step in range(STEPS):
			for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var u := float(step+corner.x)/STEPS
				var v := float(row+corner.y)/6
				var yaw := (u-0.5)*TAU
				var rim := lerpf(0.18,0.78,(1.0-cos(yaw))*0.5) + 0.018*sin(yaw*5.0+0.6)
				var h := 0.515-v*rim
				var ring: Vector4 = SKULL[0]
				for i in range(1,SKULL.size()):
					var next: Vector4 = SKULL[i]
					if h >= next.x:
						ring = ring.lerp(next,clampf((ring.x-h)/(ring.x-next.x),0.0,1.0))
						break
					ring = next
				var n := Vector3(sin(yaw),maxf(0.1,h*2),-cos(yaw)).normalized()
				st.set_normal(n)
				st.set_uv(Vector2(u*2.0,v))
				st.add_vertex(Vector3(sin(yaw)*(ring.y+0.025),h+0.008,-cos(yaw)*(ring.z+0.024)+ring.w))
	st.index()
	st.generate_tangents()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.scale = axes
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	node.material_override = mat
	Surface.paint(node, Surface.Finish.HAIR)
	parent.add_child(node)
