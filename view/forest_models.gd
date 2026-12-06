extends RefCounted

static var _trees: Dictionary = {}
static var _material: StandardMaterial3D


static func add_tree(parent: Node3D, biome: String, cell: Vector2i) -> void:
	var variant := posmod(cell.x * 13 + cell.y * 7, 8)
	var instance := MeshInstance3D.new()
	instance.mesh = tree_mesh(biome, variant)
	instance.scale = Vector3.ONE * (0.8 + posmod(cell.x * 17 + cell.y * 41, 23) * 0.018)
	instance.material_override = _material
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
	view.material_override = _material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)


static func tree_mesh(biome: String, variant: int) -> ArrayMesh:
	var key := "%s/%d" % [biome, variant]
	if not _trees.has(key):
		_trees[key] = _make_tree(biome, variant)
	return _trees[key]


static func _make_tree(biome: String, variant: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = variant + 103
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.97
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var oak := biome == "woodland" or (biome == "moor" and variant % 2 == 0)
	var height := random.randf_range(2.2, 3.1)
	var lean := Vector3(random.randf_range(-0.17, 0.17), 0, random.randf_range(-0.12, 0.12))
	var wood := Color("#69513a") if oak else Color("#554437")
	_trunk(surface, Vector3.ZERO, lean + Vector3.UP * (height * 0.84), 0.14, 0.035, wood)
	for root: int in range(5):
		var yaw := TAU * root / 5
		_trunk(surface, Vector3.UP * 0.19, Vector3(cos(yaw), 0.024, sin(yaw)) * 0.34, 0.12, 0.029, wood.darkened(0.12))
	if oak:
		var leaf := Color("#506838") if biome == "woodland" else Color("#927747")
		for b: int in range(6):
			var angle := TAU * b / 6 + variant * 0.67
			var spread := Vector3(sin(angle), 0.0, cos(angle)) * random.randf_range(0.44, 0.82)
			var end := lean + spread + Vector3.UP * (height * random.randf_range(0.62, 0.89))
			_trunk(surface, Vector3.UP * (height * 0.46), end, 0.068, 0.022, wood)
			_cluster(surface, end + Vector3.UP * 0.28, Vector3(0.63, 0.52, 0.63) * random.randf_range(0.71, 1.29), leaf.lightened(b * 0.027), random)
		_cluster(surface, lean + Vector3.UP * height * 0.96, Vector3(0.61, 0.62, 0.61), leaf.lightened(0.11), random)
	else:
		var leaf := Color("#384f43") if biome == "alpine" else Color("#4e5b37")
		for tier: int in range(5):
			var t := tier / 4.0
			var center := lean * t + Vector3.UP * (height * lerpf(0.38, 0.85, t))
			var width := lerpf(0.77, 0.19, t)
			for b: int in range(5):
				var angle := TAU * b / 5 + tier * 1.7
				var tip := Vector3(sin(angle), -0.07, cos(angle)) * width
				_cluster(surface, center + tip * 0.54, Vector3(width * 0.68, 0.27 + width * 0.27, width * 0.68), leaf.lightened(t * 0.19), random)
			if biome == "alpine" and (tier + variant) % 3 != 0:
				_cluster(surface, center + Vector3.UP * 0.26 + Vector3(0.055, 0, -0.04), Vector3(width * 0.72, 0.16, width * 0.65), Color("#d9e1dc"), random)
		_cluster(surface, lean + Vector3.UP * (height * 0.99), Vector3(0.2, 0.31, 0.20), leaf.lightened(0.19), random)
	surface.generate_normals()
	return surface.commit()


static func _trunk(surface: SurfaceTool, start: Vector3, finish: Vector3, base: float, top: float, tint: Color) -> void:
	var direction := (finish - start).normalized()
	var axis := direction.cross(Vector3.FORWARD).normalized()
	if axis.length_squared() < 0.01:
		axis = Vector3.RIGHT
	var cross := axis.cross(direction)
	for i: int in range(7):
		var a := TAU * i / 7
		var b := TAU * (i + 1) / 7
		var first := axis * cos(a) + cross * sin(a)
		var second := axis * cos(b) + cross * sin(b)
		var shade := tint.darkened(float(i % 3) * 0.10)
		_triangle(surface, finish + first * top, start + first * base, start + second * base, shade)
		_triangle(surface, finish + first * top, start + second * base, finish + second * top, shade)


static func _cluster(surface: SurfaceTool, center: Vector3, axes: Vector3, tint: Color, random: RandomNumberGenerator) -> void:
	var points := PackedVector3Array()
	for row: int in range(3):
		for column: int in range(7):
			var angle := TAU * (column + 0.22 * row) / 7
			var radius := random.randf_range(0.73, 1.18) * (0.78 if row != 1 else 1.0)
			points.append(center + Vector3(cos(angle) * radius, (row - 1) * 0.73, sin(angle) * radius) * axes)
	for i: int in range(7):
		var next := (i + 1) % 7
		_triangle(surface, points[i], center - Vector3.UP * axes.y * 0.85, points[next], tint.darkened(0.24))
		for row: int in range(2):
			var a := i + row * 7
			var b := next + row * 7
			var shade := tint.darkened(random.randf_range(0.0, 0.18) + (1 - row) * 0.12)
			_triangle(surface, points[a], points[b], points[a + 7], shade)
			_triangle(surface, points[b], points[b + 7], points[a + 7], shade.lightened(0.07))
		_triangle(surface, points[14 + i], points[14 + next], center + Vector3.UP * axes.y, tint.lightened(0.16))


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	for point: Vector3 in [a, b, c]:
		surface.set_color(tint)
		surface.add_vertex(point)
