extends Node3D

const Details := preload("res://view/scene_details.gd")
const STYLES := {
	"tower": {"speed": 27.0, "arc": 0.26, "trail": 0.26, "tint": Color("#ffd996")},
	"cannon": {"speed": 35.0, "arc": 0.32, "trail": 0.42, "tint": Color("#e8aa73")},
	"frost": {"speed": 24.0, "arc": 0.16, "trail": 0.32, "tint": Color("#9feaff")},
	"fire": {"speed": 18.0, "arc": 0.52, "trail": 0.31, "tint": Color("#ff793c")},
	"arcane": {"speed": 0.0, "arc": 0.0, "trail": 0.0, "tint": Color("#cf9aff")},
	"poison": {"speed": 17.0, "arc": 1.12, "trail": 0.33, "tint": Color("#a3e45b")}
}

signal arrived(point: Vector3)

var can_see: Callable
var _kind: String
var _style: Dictionary
var _from: Vector3
var _end: Vector3
var _original_end: Vector3
var _target: Node3D
var _target_height: float
var _age := 0.0
var _duration := 0.0
var _head: Node3D
var _trail: Array[MeshInstance3D] = []
var _trail_scales: Array[Vector3] = []
var _flash: MeshInstance3D
var _started := false


func launch(kind: String, origin: Vector3, destination: Vector3, target: Node3D = null,
		target_height: float = 0.0, age: float = 0.0) -> void:
	_kind = kind
	_style = STYLES[kind]
	_from = origin
	_original_end = destination
	_end = destination
	_target = target
	_target_height = target_height
	_duration = 0.16 if kind == "arcane" else clampf(origin.distance_to(destination) / float(_style["speed"]), 0.105, 0.42)
	_age = maxf(0.0, age)
	_started = true
	if _age >= _duration:
		_advance(0.0)
		return
	_build_effect()
	_advance(0.0)


func _process(delta: float) -> void:
	if _started and not is_queued_for_deletion():
		_advance(delta)


func _advance(delta: float) -> void:
	_age += delta
	if is_instance_valid(_target) and _target.is_visible_in_tree():
		var until := _target.global_position + Vector3.UP * _target_height
		_end = _original_end + (until - _original_end).limit_length(1.75)
	var progress := clampf(_age / _duration, 0.0, 1.0)
	if progress >= 1.0:
		arrived.emit(_end)
		queue_free()
		return
	if _kind == "arcane":
		_animate_lightning(progress)
	else:
		_animate_flight(progress)
	if _flash != null:
		var fade := clampf(_age / 0.115, 0.0, 1.0)
		_flash.scale = Vector3.ONE * (0.36 + fade * 1.77)
		_flash.transparency = smoothstep(0.02, 0.97, fade)
		_flash.visible = fade < 1.0 and _visible_at(_from)


func _build_effect() -> void:
	var tint: Color = _style["tint"]
	if _kind == "arcane":
		for index: int in range(13):
			var bolt := _glow(Details._box(self, Vector3.ZERO, Vector3.ONE, tint.lightened(0.34 if index < 8 else 0.05)))
			_trail.append(bolt)
		return
	_head = Node3D.new()
	add_child(_head)
	match _kind:
		"tower":
			Details._box(_head, Vector3(0, 0, 0.084), Vector3(0.034, 0.034, 0.51), Color("#96633a"))
			_glow(Details._frustum(_head, Vector3(0, 0, -0.212), 0.004, 0.050, 0.153, tint.lightened(0.29), 4)).rotation.x = -PI * 0.5
			for angled: float in [0.0, PI * 0.5]:
				Details._box(_head, Vector3(0, 0, 0.266), Vector3(0.108, 0.016, 0.17), Color("#e5d7b4")).rotation.z = angled
		"cannon":
			var shot := Details._ellipsoid(_head, Vector3.ZERO, Vector3.ONE * 0.265, Color("#393e46"))
			var iron := shot.material_override as StandardMaterial3D
			iron.metallic = 0.57
			iron.roughness = 0.35
			_flash = _glow(Details._frustum(self, Vector3.ZERO, 0.025, 0.201, 0.50, Color("#ffc971"), 7))
			_flash.global_position = _from
			var heading := _end - _from
			_flash.quaternion = Quaternion(Vector3.UP, heading.normalized() if not heading.is_zero_approx() else Vector3.FORWARD)
		"frost":
			_ice_needle(_head, Vector3.ZERO, 0.082, 0.47, tint.lightened(0.29))
			for side: int in [-1, 1]:
				_ice_needle(_head, Vector3(side * 0.105, 0.039, 0.08), 0.041, 0.238, tint)
		"fire":
			_glow(Details._ellipsoid(_head, Vector3.ZERO, Vector3.ONE * 0.32, Color("#ffbb53")))
			for index: int in range(4):
				var angle := index * TAU / 4.0
				_glow(Details._frustum(_head, Vector3(cos(angle) * 0.087, sin(angle) * 0.087, 0.143), 0.01, 0.105, 0.36, tint, 5)).rotation.x = PI * 0.5
		"poison":
			Details._frustum(_head, Vector3.ZERO, 0.108, 0.106, 0.30, Color("#6a914b"), 7)
			_glow(Details._frustum(_head, Vector3(0, -0.041, 0), 0.113, 0.11, 0.15, tint.darkened(0.17), 7))
			Details._frustum(_head, Vector3.UP * 0.17, 0.068, 0.079, 0.09, Color("#b18454"), 8)
	for index: int in range(7):
		var dim := float(index) / 7.0
		var part: MeshInstance3D
		if _kind == "frost":
			part = _ice_needle(self, Vector3.ZERO, 0.041, 0.21, tint.lerp(Color.WHITE, dim * 0.36))
		elif _kind == "cannon":
			part = _glow(Details._ellipsoid(self, Vector3.ZERO, Vector3.ONE * 0.19, Color("#958779").lightened(dim * 0.26)))
		else:
			var size := 0.039 if _kind == "tower" else 0.11
			part = _glow(Details._ellipsoid(self, Vector3.ZERO, Vector3.ONE * size, tint.lightened(dim * 0.2)))
		_trail.append(part)
		_trail_scales.append(part.scale)


func _ice_needle(parent: Node3D, at: Vector3, radius: float, length: float, tint: Color) -> MeshInstance3D:
	var shard := _glow(Details._frustum(parent, at, 0.003, radius, length, tint, 5))
	shard.rotation.x = -PI * 0.5
	return shard


func _animate_flight(progress: float) -> void:
	var point := _flight_point(progress)
	var next := _flight_point(progress + 0.03)
	var heading := next - point
	var basis_at := Basis.looking_at(heading.normalized(), _orientation_up(heading)) if not heading.is_zero_approx() else Basis.IDENTITY
	_head.global_transform = Transform3D(basis_at, point)
	_head.visible = _visible_at(point)
	match _kind:
		"cannon":
			_head.rotate_object_local(Vector3.RIGHT, progress * TAU)
		"frost", "fire":
			_head.rotate_object_local(Vector3.FORWARD, progress * TAU * 0.85)
		"poison":
			_head.rotate_object_local(Vector3.RIGHT, progress * TAU * 1.55)
	for index: int in range(_trail.size()):
		var mote := _trail[index]
		var lag := float(index + 1) * float(_style["trail"]) / _trail.size()
		var tail := progress - lag
		if tail < 0.0:
			mote.hide()
			continue
		var location := _flight_point(tail)
		var faded := float(index) / _trail.size()
		match _kind:
			"cannon":
				location.y += faded * 0.23
			"frost", "fire":
				location += basis_at.x * sin(index * 2.4) * faded * 0.29 + Vector3.UP * faded * 0.10
			"poison":
				location.y -= faded * 0.23
		mote.global_position = location
		mote.visible = _visible_at(location)
		mote.scale = _trail_scales[index] * (0.50 + faded * 1.6 if _kind == "cannon" else 1.10 - faded * 0.59)
		mote.transparency = 0.27 + faded * 0.69 if _kind == "cannon" else faded * 0.84


func _animate_lightning(progress: float) -> void:
	var heading := _end - _from
	var normal := _orientation_up(heading)
	var across := heading.normalized().cross(normal)
	var previous := _from
	var fade := smoothstep(0.33, 1.0, progress)
	for index: int in range(8):
		var fraction := float(index + 1) / 8.0
		var pulse := sin(fraction * PI) * (0.18 + progress * 0.13)
		var point := _from.lerp(_end, fraction) + (normal * cos(index * 2.6 + progress * 12.0) + across * sin(index * 2.6 + progress * 12.0)) * pulse
		_beam_segment(_trail[index], previous, point, 0.061 - fade * 0.030, fade)
		if index > 0 and index < 6:
			var spark := point + (normal * 0.26 + across * cos(index * 2.2) * 0.29) * (1.0 - progress * 0.45)
			_beam_segment(_trail[7 + index], point, spark, 0.027, minf(1, fade + 0.12))
		previous = point


func _beam_segment(mesh: MeshInstance3D, first: Vector3, last: Vector3, width: float, opacity: float) -> void:
	var distance := last - first
	if distance.is_zero_approx():
		mesh.hide()
		return
	var midpoint := (first + last) * 0.5
	mesh.global_transform = Transform3D(Basis.looking_at(distance.normalized(), _orientation_up(distance)), midpoint)
	mesh.scale = Vector3(width, width, distance.length() + 0.016)
	mesh.transparency = opacity
	mesh.visible = _visible_at(midpoint)


func _flight_point(progress: float) -> Vector3:
	return _from.lerp(_end, progress) + Vector3.UP * (sin(progress * PI) * float(_style["arc"]))


func _orientation_up(heading: Vector3) -> Vector3:
	return Vector3.RIGHT if absf(heading.normalized().dot(Vector3.UP)) > 0.96 else Vector3.UP


func _visible_at(at: Vector3) -> bool:
	return not can_see.is_valid() or can_see.call(at)


func _glow(part: MeshInstance3D) -> MeshInstance3D:
	var material := part.material_override as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part