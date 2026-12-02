extends Node3D

var _pieces: Array[MeshInstance3D] = []
var _velocities: Array[Vector3] = []
var _age := 0.0
var _lifetime := 0.5
var _ring: MeshInstance3D
var _flash: MeshInstance3D


func burst(kind: String, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tint: Color = {
		"cannon": Color("#ffc365"), "frost": Color("#b2f6ff"), "fire": Color("#ff6942"),
		"arcane": Color("#d6a5ff"), "poison": Color("#a8e857"),
	}.get(kind, Color("#ffe4ac"))
	var count := 7
	match kind:
		"cannon":
			count = 13
			_lifetime = 0.57
			_ring = _make_ring(tint, false)
			var flash_mesh := SphereMesh.new()
			flash_mesh.radius = 0.50
			flash_mesh.height = 1.0
			flash_mesh.radial_segments = 12
			flash_mesh.rings = 6
			_flash = _mesh(flash_mesh, Color("#ffe4a5"))
			_flash.scale = Vector3.ONE * 0.35
		"arcane":
			count = 6
			_lifetime = 0.62
			_ring = _make_ring(tint, true)
		"poison", "frost":
			_lifetime = 0.68
		"fire":
			count = 10
	for index: int in range(count):
		var angle := TAU * index / count + rng.randf_range(-0.2, 0.2)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var velocity := direction * rng.randf_range(0.65, 1.65) + Vector3.UP * rng.randf_range(0.35, 1.3)
		var mesh: Mesh
		match kind:
			"frost":
				mesh = _snowflake()
			"poison":
				var bubble := SphereMesh.new()
				bubble.radius = 0.066 + index * 0.006
				bubble.height = bubble.radius * 2.0
				bubble.radial_segments = 8
				bubble.rings = 4
				mesh = bubble
				velocity.y *= 1.6
			"fire":
				mesh = _shard(0.08, 0.24)
				velocity.y *= 2.2
			"cannon":
				mesh = _shard(0.09, 0.18)
				velocity *= 2.0
			"arcane":
				mesh = _shard(0.055, 0.38)
			_:
				mesh = _shard(0.037, 0.24 if kind == "tower" else 0.32)
		var piece := _mesh(mesh, tint.lerp(Color.WHITE, rng.randf_range(0.0, 0.37)))
		piece.position = direction * rng.randf_range(0.08, 0.28)
		piece.rotation = Vector3(rng.randf_range(-1.0, 1.0), angle, rng.randf_range(-1.2, 1.2))
		_pieces.append(piece)
		_velocities.append(velocity)


func _process(delta: float) -> void:
	_age += delta
	var progress := _age / _lifetime
	if progress >= 1.0:
		queue_free()
		return
	var fade := smoothstep(0.11, 1.0, progress)
	for index: int in range(_pieces.size()):
		var piece := _pieces[index]
		piece.position += _velocities[index] * delta
		piece.rotate_x(delta * 2.6)
		piece.rotate_z(delta * 1.9)
		piece.transparency = fade
	if _ring != null:
		_ring.scale = Vector3.ONE * (0.32 + progress * 2.8)
		_ring.transparency = fade
	if _flash != null:
		_flash.scale = Vector3.ONE * (0.35 + minf(1.0, progress * 4.0))
		_flash.transparency = smoothstep(0.0, 0.27, progress)


func _make_ring(tint: Color, vertical: bool) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.37
	mesh.outer_radius = 0.48
	mesh.rings = 24
	mesh.ring_segments = 6
	var ring := _mesh(mesh, tint)
	if vertical:
		ring.rotation.x = PI * 0.5
	return ring


func _snowflake() -> Mesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for ray: int in range(6):
		var direction := Vector3(cos(ray * TAU / 6.0), sin(ray * TAU / 6.0), 0.0)
		var across := Vector3(-direction.y, direction.x, 0.0)
		_stroke(mesh, Vector3.ZERO, direction * 0.17, 0.013)
		for side: float in [-1.0, 1.0]:
			_stroke(mesh, direction * 0.10, direction * 0.145 + across * side * 0.043, 0.010)
	mesh.surface_end()
	return mesh


func _stroke(mesh: ImmediateMesh, a: Vector3, b: Vector3, width: float) -> void:
	var edge := (b - a).normalized().cross(Vector3.BACK) * width * 0.5
	for point: Vector3 in [a - edge, b - edge, b + edge, a - edge, b + edge, a + edge]:
		mesh.surface_add_vertex(point)


func _shard(radius: float, length: float) -> Mesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.005
	cone.bottom_radius = radius
	cone.height = length
	cone.radial_segments = 4
	return cone


func _mesh(shape: Mesh, tint: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece