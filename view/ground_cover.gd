extends RefCounted

const Terrain := preload("res://simulation/terrain.gd")
const FOLIAGE_SHADER := preload("res://view/ground_cover.gdshader")
const SPECIMENS := preload("res://view/art/understory.png")
enum Plant { FESCUE, FERN, BILBERRY, HEATHER }
const CROWNS := preload("res://view/art/understory_crowns.png")
const SECTION := 24


static func populate(parent: Node3D, terrain: Terrain, size: int, outpost: Vector2, biome: String, trails: Image, rock_material: ShaderMaterial, fog: ImageTexture) -> ShaderMaterial:
	var foliage := ShaderMaterial.new()
	foliage.shader = FOLIAGE_SHADER
	foliage.set_shader_parameter("specimens", SPECIMENS)
	foliage.set_shader_parameter("crowns", CROWNS)
	foliage.set_shader_parameter("alpine", biome == "alpine")
	foliage.set_shader_parameter("hunter_fog", fog)
	foliage.set_shader_parameter("board_size", float(size))
	var leaves := _leaf_mesh(foliage)
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.map_seed ^ 0x651acd
	var rock_meshes: Array[Mesh] = []
	for i in range(3):
		rock_meshes.append(_outcrop(rock_material, rng))
	var patch := FastNoiseLite.new()
	patch.seed = int(rng.randi())
	patch.frequency = 0.13
	var access := {}
	for site: Dictionary in terrain.sites:
		var approach: Rect2i = site["ramp"].grow(2)
		for y in range(approach.position.y, approach.end.y):
			for x in range(approach.position.x, approach.end.x):
				access[Vector2i(x, y)] = true
	for z in range(0, size, SECTION):
		for x in range(0, size, SECTION):
			var plants: Array[Transform3D] = []
			var species := PackedColorArray()
			var stones: Array = [[], [], []]
			for y in range(z, mini(z + SECTION, size)):
				for col in range(x, mini(x + SECTION, size)):
					var cell := Vector2i(col, y)
					if access.has(cell):
						continue
					var p := Vector2(cell) + Vector2(rng.randf_range(0.12, 0.88), rng.randf_range(0.12, 0.88))
					if p.distance_squared_to(outpost) < 33.0:
						continue
					if terrain.cliffs.has(cell):
						if rng.randf() < 0.41:
							_place_rocks(terrain, p, stones, rng)
						continue
					var trail := trails.get_pixelv(cell).r
					var growth := smoothstep(-0.45, 0.55, patch.get_noise_2dv(p))
					if trail > 0.68 or rng.randf() > (0.12 + growth * 0.62) * (1.0 - trail):
						continue
					if biome == "alpine" and rng.randf() > 0.65:
						continue
					var h := terrain.elevation(p)
					if h > 0.35 and h < terrain.height - 0.28:
						continue
					if trail >= 0.24 or growth <= 0.4 or rng.randf() >= 0.30:
						continue
					var kind: Plant
					if biome == "moor":
						kind = Plant.HEATHER if rng.randf() < 0.78 else Plant.BILBERRY
					elif biome == "alpine":
						kind = Plant.BILBERRY if rng.randf() < 0.66 else Plant.HEATHER
					else:
						kind = Plant.FERN if rng.randf() < 0.62 else Plant.BILBERRY
					var width := rng.randf_range(0.55, 1.12)
					var height := width * rng.randf_range(0.40, 0.65)
					var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(width, height, width))
					plants.append(Transform3D(basis, Vector3(p.x, h - 0.025, p.y)))
					species.append(Color(float(kind) / 3.0, rng.randf(), 0.0, 1.0))
			_batch(parent, leaves, plants, species)
			for i in range(rock_meshes.size()):
				_batch(parent, rock_meshes[i], stones[i], PackedColorArray())
	return foliage


static func _place_rocks(terrain: Terrain, point: Vector2, stones: Array, rng: RandomNumberGenerator) -> void:
	var dx := terrain.elevation(point - Vector2.RIGHT * 0.4) - terrain.elevation(point + Vector2.RIGHT * 0.4)
	var dz := terrain.elevation(point - Vector2.DOWN * 0.4) - terrain.elevation(point + Vector2.DOWN * 0.4)
	var down := Vector2(dx, dz)
	if down.length_squared() < 0.10:
		return
	down = down.normalized()
	var along := Vector2(down.y, -down.x)
	var yaw := atan2(down.x, down.y)
	# A broken ledge embedded in the face, with smaller fallen pieces at the foot.
	var shelf := point + down * 0.12
	var scale := Vector3(rng.randf_range(0.70, 1.48), rng.randf_range(0.28, 0.72), rng.randf_range(0.36, 0.70))
	var basis := Basis(Vector3.UP, yaw + rng.randf_range(-0.33, 0.33)).scaled_local(scale)
	stones[rng.randi_range(0, 2)].append(Transform3D(basis, Vector3(shelf.x, terrain.elevation(shelf), shelf.y)))
	for i in range(rng.randi_range(1, 3)):
		var toe := shelf + down * rng.randf_range(0.85, 1.48) + along * rng.randf_range(-0.63, 0.63)
		var radius := rng.randf_range(0.13, 0.49)
		var tilt := Basis(Vector3.UP, yaw + rng.randf_range(-1.0, 1.0)) * Basis(Vector3.RIGHT, rng.randf_range(-0.24, 0.24))
		tilt = tilt.scaled_local(Vector3(radius, radius * 0.51, radius * 0.77))
		stones[rng.randi_range(0, 2)].append(Transform3D(tilt, Vector3(toe.x, terrain.elevation(toe), toe.y)))


static func _batch(parent: Node3D, mesh: Mesh, transforms: Array, data: PackedColorArray) -> void:
	if transforms.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = not data.is_empty()
	instances.mesh = mesh
	instances.instance_count = transforms.size()
	for i in range(transforms.size()):
		instances.set_instance_transform(i, transforms[i])
		if instances.use_custom_data:
			instances.set_instance_custom_data(i, data[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = instances
	if instances.use_custom_data:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _leaf_mesh(material: ShaderMaterial) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	# Side leaves fill the silhouette when viewed across hillsides.
	for fan in range(2):
		var basis := Basis(Vector3.UP, fan * PI * 0.54)
		for half in range(2):
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var u := (half + corner.x) * 0.5
				var t := float(corner.y)
				var h := t * (0.72 - fan * 0.07)
				var reach := (u - 0.5) * (u - 0.5) * 0.32 - 0.06 + t * 0.12
				st.set_uv2(Vector2.ZERO)
				st.set_uv(Vector2(u, 1.0 - t))
				st.set_normal((basis * Vector3((u - 0.5) * 0.5, 1.0, 0.34)).normalized())
				st.add_vertex(basis * Vector3(u - 0.5, h, reach))
	# The RTS camera sees the crown from above. Shape a low convex canopy
	# around each plant's rosette, with its outer fronds dipping into the sides.
	for y in range(4):
		for x in range(4):
			for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
				var uv := Vector2(Vector2i(x, y) + corner) * 0.25
				var offset := uv - Vector2(0.5, 0.5)
				var h := 0.73 - offset.length_squared() * 2.3
				st.set_uv2(Vector2.RIGHT)
				st.set_uv(uv)
				st.set_normal(Vector3(offset.x * 1.8, 1.0, offset.y * 1.8).normalized())
				st.add_vertex(Vector3(offset.x * 1.12, maxf(0.0, h), offset.y * 1.12))
	st.index()
	return st.commit()


static func _outcrop(material: ShaderMaterial, rng: RandomNumberGenerator) -> ArrayMesh:
	const SIDES := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	var rings: Array[PackedVector3Array] = []
	var outline := PackedVector2Array()
	for i in range(SIDES):
		var angle := (i + rng.randf_range(-0.22, 0.22)) * TAU / SIDES
		outline.append(Vector2(cos(angle), sin(angle)) * rng.randf_range(0.82, 1.12))
	# Tilted, chipped bedding planes stay aligned across adjacent faces.
	for level in range(4):
		var ring := PackedVector3Array()
		for q in outline:
			var width: float = [0.76, 1.0, 0.87, 0.61][level] * rng.randf_range(0.89, 1.06)
			var h: float = [-0.75, -0.13, 0.50, 0.91][level] + q.x * 0.29 + rng.randf_range(-0.11, 0.11)
			ring.append(Vector3(q.x * width + level * 0.045, h, q.y * width))
		rings.append(ring)
	for i in range(SIDES):
		var next := (i + 1) % SIDES
		for j in range(3):
			_facet(st, rings[j][i], rings[j][next], rings[j + 1][i])
			_facet(st, rings[j][next], rings[j + 1][next], rings[j + 1][i])
		_facet(st, rings[3][i], rings[3][next], Vector3(0.12, 0.98, 0.04))
		_facet(st, rings[0][next], rings[0][i], Vector3(0.0, -0.78, 0.0))
	st.index()
	return st.commit()


static func _facet(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	st.set_normal(n)
	st.set_color(Color(0.84, 0.74, 0.0))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
