extends Node3D

const State := preload("res://simulation/match_state.gd")
const Unit := preload("res://simulation/unit_state.gd")
const LIFETIME_MS := 2000

var _state: State
var _viewer := 0
var _frame := 0
var _now := 0
var _paths := {}
var _prints: Array[Dictionary] = []
var _materials := {}
var _plane := PlaneMesh.new()


func configure(state: State) -> void:
	_state = state
	_plane.size = Vector2.ONE
	var masks := {
		"boot": [Vector4(0.50, 0.38, 0.28, 0.29), Vector4(0.50, 0.72, 0.21, 0.20)],
		"troll": [Vector4(0.51, 0.59, 0.25, 0.32), Vector4(0.32, 0.29, 0.14, 0.14),
			Vector4(0.54, 0.19, 0.12, 0.14), Vector4(0.73, 0.26, 0.10, 0.12)],
		"wolf": [Vector4(0.50, 0.68, 0.27, 0.20), Vector4(0.25, 0.46, 0.11, 0.13),
			Vector4(0.41, 0.28, 0.11, 0.15), Vector4(0.59, 0.28, 0.11, 0.15), Vector4(0.75, 0.46, 0.11, 0.13)],
	}
	for kind: String in masks:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_texture = _stamp_texture(masks[kind])
		material.albedo_color = Color("#353d48") if state.biome == "alpine" else Color("#211b15")
		_materials[kind] = material


func begin_frame(viewer: int) -> void:
	_frame += 1
	_now = Time.get_ticks_msec()
	if viewer == _viewer:
		return
	_viewer = viewer
	_paths.clear()
	for mark: Dictionary in _prints:
		mark["node"].hide()
		mark["node"].queue_free()
	_prints.clear()


func sample(unit: Unit, position: Vector2, owner: int, kind: String, shown: bool) -> void:
	var id := unit.get_instance_id()
	if not shown or (_viewer == 2 and not _state.hunt_started()):
		_paths.erase(id)
		return
	var trail: Dictionary = _paths.get(id, {})
	if trail.is_empty():
		_paths[id] = {"point": position, "distance": 0.0, "side": 1, "frame": _frame}
		return
	trail["frame"] = _frame
	var before: Vector2 = trail["point"]
	trail["point"] = position
	var movement := position - before
	var distance := movement.length()
	if distance > 1.25 or (unit.position == unit.previous_position and distance > 0.32):
		trail["distance"] = 0.0
		return
	if is_zero_approx(distance) or unit.position == unit.previous_position:
		return
	var spacing := 0.54 if kind == "troll" else 0.32
	var heading := movement / distance
	var right := Vector2(heading.y, -heading.x)
	var offset := spacing - float(trail["distance"])
	while offset <= distance:
		var side := int(trail["side"])
		var width := 0.20 if kind == "troll" else (0.12 if kind == "wolf" else 0.09)
		var point := before + heading * offset + right * width * side
		_stamp(point, heading, kind, owner)
		trail["side"] = -side
		offset += spacing
	trail["distance"] = fposmod(float(trail["distance"]) + distance, spacing)


func end_frame() -> void:
	for id: int in _paths.keys():
		if _paths[id]["frame"] != _frame:
			_paths.erase(id)
	while not _prints.is_empty() and _now - int(_prints.front()["time"]) >= LIFETIME_MS:
		_prints.pop_front()["node"].queue_free()
	for mark: Dictionary in _prints:
		var instance: MeshInstance3D = mark["node"]
		var point: Vector2 = mark["point"]
		instance.visible = _visible_ground(point, int(mark["owner"]))
		if instance.visible:
			var material := instance.material_override as StandardMaterial3D
			var age := float(_now - int(mark["time"])) / LIFETIME_MS
			material.albedo_color.a = 0.55 * (1.0 - smoothstep(0.28, 1.0, age))


func _visible_ground(point: Vector2, owner: int) -> bool:
	if _viewer == 2:
		return _state.hunt_started() and (owner == 2 or _state.hunter_can_see(point))
	return owner != 2 or _state.elf_can_see(point)


func _stamp(point: Vector2, heading: Vector2, kind: String, owner: int) -> void:
	if not Rect2(0, 0, _state.size, _state.size).has_point(point):
		return
	var terrain = _state.terrain
	var x_slope: float = terrain.elevation(point + Vector2(0.09, 0)) - terrain.elevation(point - Vector2(0.09, 0))
	var z_slope: float = terrain.elevation(point + Vector2(0, 0.09)) - terrain.elevation(point - Vector2(0, 0.09))
	var up := Vector3(-x_slope, 0.18, -z_slope).normalized()
	var along := Vector3(heading.x, 0, heading.y).slide(up).normalized()
	var dimensions := Vector2(0.35, 0.46) if kind == "troll" else (Vector2(0.18, 0.22) if kind == "wolf" else Vector2(0.16, 0.26))
	var instance := MeshInstance3D.new()
	instance.mesh = _plane
	instance.material_override = _materials[kind].duplicate()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	instance.transform = Transform3D(Basis(up.cross(along) * dimensions.x, up, along * dimensions.y),
		Vector3(point.x, terrain.elevation(point) + 0.028, point.y))
	_prints.append({"node": instance, "point": point, "owner": owner, "time": _now})


func _stamp_texture(pads: Array) -> ImageTexture:
	var canvas := Image.create_empty(32, 48, false, Image.FORMAT_RGBA8)
	for y: int in range(canvas.get_height()):
		for x: int in range(canvas.get_width()):
			var uv := Vector2(float(x) / 31.0, float(y) / 47.0)
			var alpha := 0.0
			for pad: Vector4 in pads:
				var ellipse := (uv - Vector2(pad.x, pad.y)) / Vector2(pad.z, pad.w)
				alpha = maxf(alpha, 1.0 - smoothstep(0.79, 1.0, ellipse.length()))
			canvas.set_pixel(x, y, Color(1, 1, 1, alpha))
	return ImageTexture.create_from_image(canvas)
