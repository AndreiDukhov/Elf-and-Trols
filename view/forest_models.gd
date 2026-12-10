extends RefCounted

static var _trees: Dictionary = {}
const OAK := preload("res://view/art/oak.png")
const FIR := preload("res://view/art/fir.png")
const BARK := preload("res://view/art/timber.jpg")
static var _materials: Dictionary = {}


static func add_tree(parent: Node3D, biome: String, cell: Vector2i) -> void:
	var variant := posmod(cell.x * 13 + cell.y * 7, 8)
	var instance := MeshInstance3D.new()
	instance.mesh = tree_mesh(biome, variant)
	instance.scale = Vector3.ONE * (0.8 + posmod(cell.x * 17 + cell.y * 41, 23) * 0.018)
	instance.rotation.y = float(posmod(cell.x * 31 + cell.y * 19, 79)) * 0.079
	parent.add_child(instance)
	parent.set_meta("tree_mesh", instance)


static func crown_covers(tree: MeshInstance3D, eye: Vector3, subject: Vector3) -> bool:
	var bounds := tree.get_aabb()
	var center := bounds.get_center() + Vector3.UP * bounds.size.y * 0.13
	var radius := bounds.size * Vector3(0.52, 0.39, 0.52)
	var start := (tree.to_local(eye) - center) / radius
	var finish := (tree.to_local(subject) - center) / radius
	var ray := finish - start
	var squared := ray.length_squared()
	if squared < 0.00001:
		return false
	var nearest := start + ray * clampf(-start.dot(ray) / squared, 0.0, 1.0)
	return nearest.length_squared() < 1.0


static func add_grove(parent: Node3D, transforms: Array, biome: String, variant: int) -> void:
	if transforms.is_empty():
		return
	var grove := MultiMesh.new()
	grove.transform_format = MultiMesh.TRANSFORM_3D
	grove.mesh = tree_mesh(biome, variant)
	grove.instance_count = transforms.size()
	for index: int in range(transforms.size()):
		grove.set_instance_transform(index, transforms[index])
	var view := MultiMeshInstance3D.new()
	view.multimesh = grove
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)


static func tree_mesh(biome: String, variant: int) -> ArrayMesh:
	var key := "%s/%d" % [biome, variant]
	if not _trees.has(key):
		_trees[key] = _make_tree(biome, variant)
	return _trees[key]


static func _material_for(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if key == "bark":
		material.albedo_texture = BARK
	else:
		material.albedo_texture = OAK if key == "oak" else FIR
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.32
		material.backlight_enabled = true
		material.backlight = Color("#544e2f")
	_materials[key] = material
	return material


static func _make_tree(biome: String, variant: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 103 + variant
	var oak := biome == "woodland" or (biome == "moor" and variant % 2 == 0)
	var height := random.randf_range(2.35, 3.14)
	var lean := Vector3(random.randf_range(-0.15,0.15),0,random.randf_range(-0.12,0.12))
	var trunk := SurfaceTool.new()
	var leaves := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	trunk.set_material(_material_for("bark"))
	leaves.set_material(_material_for("oak" if oak else "fir"))
	var top := Vector3.UP*height+lean
	var fork := top*(0.47 if oak else 0.39)
	_limb(trunk,Vector3.ZERO,fork,0.13,0.098)
	_limb(trunk,fork,top,0.099,0.009)
	for root in range(5):
		var angle := TAU*root/5.0 + variant
		_limb(trunk,Vector3.UP*0.19,Vector3(sin(angle)*0.34,-0.045,cos(angle)*0.34),0.105,0.012)
	if oak:
		for b in range(11):
			var yaw := b*2.39996 + random.randf_range(-0.2,0.2)
			var direction := Vector3(sin(yaw),0,cos(yaw))
			var level := float(b)/11
			var start := top*(0.36+0.49*level)
			var spread := lerpf(0.89,0.38,level) * random.randf_range(0.87,1.14)
			var elbow := start + direction*spread*0.66 + Vector3.UP*0.34
			_limb(trunk,start,elbow,0.060*(1.0-level*0.45),0.031)
			for twig in range(3):
				var out := direction.rotated(Vector3.UP,0.73*(twig-1))
				var end := elbow + out*spread*0.54 + Vector3.UP*random.randf_range(0.18,0.34)
				_limb(trunk,elbow,end,0.032,0.009)
				var color := Color("#dbe3c2") if biome == "woodland" else Color("#dcbb91")
				for k in range(2):
					var fan := out.rotated(Vector3.UP,0.75*(k-0.5))
					var tip := end + fan*random.randf_range(0.37,0.67) + Vector3.UP*random.randf_range(0.20,0.56)
					_spray(leaves,end-fan*0.11,tip,random.randf_range(0.34,0.52),color.darkened(random.randf()*0.16))
	else:
		# Branches descend in irregular whorls. Outer tips droop below the stem.
		for whorl in range(7):
			var level := float(whorl)/7.0
			var start := top*(0.26+level*0.74)
			var width := lerpf(1.0,0.15,level)
			for b in range(7):
				var yaw := TAU*b/7.0+whorl*1.7+random.randf_range(-0.14,0.14)
				var ray := Vector3(sin(yaw),0,cos(yaw))
				var end := start + ray*width*random.randf_range(0.85,1.1) - Vector3.UP*width*0.28
				var tint := Color("#cad1b6") if biome != "alpine" else Color("#becbcc")
				_spray(leaves,start,end,width*0.44+0.07,tint.darkened(random.randf()*0.14))
		_spray(leaves,top*0.86,top+Vector3.UP*0.14+Vector3.RIGHT*0.03,0.14,Color("#c5d3c3"))
	trunk.index()
	leaves.index()
	var mesh := trunk.commit()
	leaves.commit(mesh)
	return mesh


static func _limb(st: SurfaceTool, start: Vector3, end: Vector3, base: float, tip: float) -> void:
	var direction := (end-start).normalized()
	var axis := direction.cross(Vector3.FORWARD)
	if axis.length_squared() < 0.01:
		axis = direction.cross(Vector3.RIGHT)
	axis = axis.normalized()
	var across := axis.cross(direction)
	const SIDES := 8
	for i in range(SIDES):
		for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
			var u := float(i+corner.x)/SIDES
			var radial := axis*cos(u*TAU) + across*sin(u*TAU)
			st.set_normal(radial)
			st.set_color(Color("#bba996"))
			st.set_uv(Vector2(u,corner.y*(end-start).length()*0.85))
			st.add_vertex((start if corner.y==0 else end) + radial*(base if corner.y==0 else tip))


static func _spray(st: SurfaceTool, root: Vector3, tip: Vector3, radius: float, tint: Color) -> void:
	var along := tip-root
	var side := Vector3(along.z,0,-along.x).normalized()*radius
	# Crown and branch undersides use the same material; wind each spray
	# toward the sky so its authored leaf normals also face the key light.
	for half in range(2):
		for segment in range(2):
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u := (half + corner.x) * 0.5
				var t := (segment + corner.y) * 0.5
				var wing := (u - 0.5) * 2.0
				var bow := radius * (sin(PI * t) * 0.28 - absf(wing) * 0.42)
				var pos := root + t * along + side * wing + Vector3.UP * bow
				st.set_normal((Vector3.UP + side.normalized() * wing * 0.46 + along.normalized() * (t - 0.5) * 0.33).normalized())
				st.set_uv(Vector2(u, 1.0 - t))
				st.set_color(tint)
				st.add_vertex(pos)
