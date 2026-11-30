extends RefCounted

const TIMBER := Color("#513b2e")
const STONE := Color("#687677")
const TRIM := Color("#a3a79a")
const METAL := Color("#34494b")
const COPPER := Color("#e1ad63")
const BUILDING_SURFACE := preload("res://view/building_surface.gdshader")
static var _building_materials: Dictionary = {}


static func make_unit(parent: Node3D, height: float, team: Color, hunter: bool) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	rig.scale = Vector3.ONE * height
	rig.rotation.y = PI
	var torso := Node3D.new()
	torso.position.y = 0.43
	rig.add_child(torso)
	var width := 0.61 if hunter else 0.37
	var skin := Color("#a79866") if hunter else Color("#d8b293")
	var leather := Color("#564138") if hunter else Color("#3b514c")
	var cloth := team.darkened(0.34)
	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * width * 0.24, 0.38, 0)
		rig.add_child(leg)
		legs.append(leg)
		_ellipsoid(leg, Vector3(0, -0.09, 0), Vector3(width * 0.32, 0.25, width * 0.36), leather)
		var knee := Node3D.new()
		knee.position.y = -0.17
		leg.add_child(knee)
		knees.append(knee)
		_frustum(knee, Vector3(0, -0.085, 0), width * 0.12, width * 0.16, 0.16, METAL)
		_ellipsoid(knee, Vector3(0, -0.155, -0.05), Vector3(width * 0.34, 0.1, 0.22 if hunter else 0.16), leather.darkened(0.24))
		var arm := Node3D.new()
		arm.position = Vector3(side * width * 0.49, 0.26, -0.016)
		torso.add_child(arm)
		arms.append(arm)
		_ellipsoid(arm, Vector3(0, -0.03, 0), Vector3(width * 0.43, 0.16, width * 0.51), TRIM if side > 0 else cloth)
		_ellipsoid(arm, Vector3(0, -0.116, 0), Vector3(width * 0.29, 0.2, width * 0.32), skin if hunter else cloth)
		var elbow := Node3D.new()
		elbow.position.y = -0.166
		arm.add_child(elbow)
		elbows.append(elbow)
		_frustum(elbow, Vector3(0, -0.07, 0), width * 0.12, width * 0.14, 0.145, leather)
		_ellipsoid(elbow, Vector3(0, -0.143, -0.018), Vector3(width * 0.31, 0.098, width * 0.31), skin)
	var chest := _ellipsoid(torso, Vector3(0, 0.14, 0.025), Vector3(width, 0.34, width * 0.64), cloth)
	chest.rotation.x = 0.13 if hunter else 0.04
	_frustum(torso, Vector3(0, -0.03, 0), width * 0.45, width * 0.56, 0.18, cloth)
	_ellipsoid(torso, Vector3(0, 0.003, 0), Vector3(width * 1.03, 0.08, width * 0.76), leather)
	_box(torso, Vector3(0, 0.002, -width * 0.37), Vector3(width * 0.22, 0.066, 0.025), COPPER)
	var strap := _box(torso, Vector3(0.005, 0.145, -width * 0.283), Vector3(0.055, 0.31, 0.025), leather.darkened(0.25))
	strap.rotation.z = -0.55
	var head := Node3D.new()
	head.position = Vector3(0, 0.395 if hunter else 0.408, -0.069 if hunter else -0.014)
	torso.add_child(head)
	_ellipsoid(head, Vector3.ZERO, Vector3(width * 0.59, 0.258, width * 0.62), skin)
	if hunter:
		_ellipsoid(head, Vector3(0, -0.071, -0.081), Vector3(0.278, 0.12, 0.204), skin.darkened(0.11))
		_ellipsoid(head, Vector3(0, 0.084, 0.026), Vector3(0.31, 0.15, 0.311), leather.darkened(0.25))
		_box(head, Vector3(0, -0.022, -0.18), Vector3(0.072, 0.075, 0.07), skin.lightened(0.13))
		for side: float in [-1.0, 1.0]:
			var tusk := _frustum(head, Vector3(side * 0.098, -0.039, -0.163), 0.003, 0.029, 0.124, Color("#efdeaf"))
			tusk.rotation.z = -side * 0.19
			_box(head, Vector3(side * 0.068, 0.035, -0.156), Vector3(0.033, 0.022, 0.027), Color("#ffcb77"))
		var weapon := elbows[1]
		_frustum(weapon, Vector3(0, -0.16, -0.19), 0.026, 0.037, 0.42, leather).rotation.x = PI * 0.5
		_frustum(weapon, Vector3(0, -0.16, -0.39), 0.088, 0.059, 0.24, METAL).rotation.x = PI * 0.5
		for z: float in [-0.48, -0.36]:
			_frustum(weapon, Vector3(0, -0.16, z), 0.092, 0.092, 0.026, TRIM).rotation.x = PI * 0.5
	else:
		_ellipsoid(head, Vector3(0, 0.061, 0.037), Vector3(width * 0.84, 0.23, 0.28), team.darkened(0.40))
		_frustum(head, Vector3(0, 0.143, 0.072), 0.018, 0.107, 0.11, cloth).rotation.x = 0.57
		for side: float in [-1.0, 1.0]:
			var ear := _ellipsoid(head, Vector3(side * 0.109, 0.018, -0.025), Vector3(0.14, 0.056, 0.053), skin)
			ear.rotation.z = side * 0.53
			_box(head, Vector3(side * 0.051, 0.014, -0.105), Vector3(0.026, 0.019, 0.021), METAL)
		var cape := _frustum(torso, Vector3(0, 0.07, 0.131), 0.124, 0.155, 0.29, team)
		cape.scale = Vector3(1.3, 1, 0.24)
		cape.rotation.x = -0.13
		_frustum(elbows[1], Vector3(0, -0.14, -0.135), 0.015, 0.017, 0.27, TIMBER).rotation.x = PI * 0.5
		_box(elbows[1], Vector3(0, -0.143, -0.238), Vector3(0.111, 0.108, 0.063), TRIM)
	rig.set_meta("legs", legs)
	rig.set_meta("knees", knees)
	rig.set_meta("arms", arms)
	rig.set_meta("elbows", elbows)
	rig.set_meta("torso", torso)
	rig.set_meta("gait", 0.0)
	rig.set_meta("stride_weight", 0.0)
	rig.set_meta("pose_tick", 0.0)
	rig.set_meta("weight", 1.0 if hunter else 0.72)
	return rig


static func animate_unit(rig: Node3D, movement: Vector2, work_direction: Vector2, tick: float) -> void:
	var delta := clampf(tick - float(rig.get_meta("pose_tick")), 0, 3)
	rig.set_meta("pose_tick", tick)
	var moving := not movement.is_zero_approx()
	var heading := movement if moving else work_direction
	if not heading.is_zero_approx():
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-heading.x, -heading.y), 1.0 - exp(-delta * 0.85))
	var weight := float(rig.get_meta("weight"))
	var gait := float(rig.get_meta("gait")) + delta * minf(1.45, movement.length() * 2.35 / weight)
	var blend := lerpf(float(rig.get_meta("stride_weight")), 1.0 if moving else 0.0, 1.0 - exp(-delta * 0.68))
	rig.set_meta("gait", gait)
	rig.set_meta("stride_weight", blend)
	var legs: Array = rig.get_meta("legs")
	var knees: Array = rig.get_meta("knees")
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var torso: Node3D = rig.get_meta("torso")
	var stride := sin(gait) * blend
	for i: int in range(2):
		var swing := stride if i == 0 else -stride
		legs[i].rotation.x = swing * 0.63
		knees[i].rotation.x = maxf(0.0, -swing) * 0.78
		arms[i].rotation = Vector3(-swing * 0.48, 0, 0)
		elbows[i].rotation.x = -0.24 - maxf(0.0, swing) * 0.45
	torso.position.y = 0.43 + absf(stride) * 0.044 + sin(tick * 0.13) * 0.011 * (1.0 - blend)
	torso.rotation = Vector3(-blend * 0.16, stride * 0.12, stride * 0.06)
	if not moving and not work_direction.is_zero_approx():
		var swing := smoothstep(-0.8, 0.85, sin(tick * 0.54))
		arms[1].rotation.x = lerpf(-0.33, -2.14, swing)
		elbows[1].rotation.x = lerpf(-0.13, -0.85, swing)
		torso.rotation.x = lerpf(0.23, -0.16, swing)


static func arm_elf(rig: Node3D, heavy: bool) -> void:
	var torso: Node3D = rig.get_meta("torso")
	var arms: Array = rig.get_meta("elbows")
	var hand: Node3D = arms[1]
	_box(hand, Vector3(0, -0.14, -0.22), Vector3(0.055, 0.047, 0.32), TRIM)
	var tip := _frustum(hand, Vector3(0, -0.14, -0.40), 0.005, 0.031, 0.09, TRIM)
	tip.rotation.x = -PI * 0.5
	_box(hand, Vector3(0, -0.14, -0.13), Vector3(0.12, 0.06, 0.05), COPPER)
	var shield := _frustum(arms[0], Vector3(-0.10, -0.11, -0.05), 0.13, 0.135, 0.035, METAL, 8)
	shield.rotation.z = PI * 0.5
	if heavy:
		_box(torso, Vector3(0, 0.14, -0.12), Vector3(0.34, 0.21, 0.10), TRIM)
		_box(torso, Vector3(0, 0.18, -0.183), Vector3(0.08, 0.11, 0.022), COPPER)


static func make_wolf(parent: Node3D) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	var fur := Color("#685b55")
	_ellipsoid(rig, Vector3(0, 0.52, 0.06), Vector3(0.47, 0.43, 0.91), fur)
	_ellipsoid(rig, Vector3(0, 0.61, -0.27), Vector3(0.48, 0.48, 0.46), fur.lightened(0.12))
	_ellipsoid(rig, Vector3(0, 0.69, -0.57), Vector3(0.35, 0.32, 0.42), fur.darkened(0.14))
	_ellipsoid(rig, Vector3(0, 0.61, -0.76), Vector3(0.23, 0.17, 0.39), fur.darkened(0.23))
	for side: float in [-1.0, 1.0]:
		var ear := _frustum(rig, Vector3(side * 0.105, 0.87, -0.47), 0.005, 0.078, 0.22, fur.darkened(0.25), 4)
		ear.rotation.z = -side * 0.22
		_box(rig, Vector3(side * 0.12, 0.72, -0.704), Vector3(0.059, 0.041, 0.032), Color("#f2bd70"))
	var tail := _ellipsoid(rig, Vector3(0, 0.36, 0.59), Vector3(0.16, 0.21, 0.56), fur.darkened(0.21))
	tail.rotation.x = 0.62
	var legs: Array[Node3D] = []
	for z: float in [-0.28, 0.32]:
		for x: float in [-0.14, 0.14]:
			var leg := Node3D.new()
			rig.add_child(leg)
			leg.position = Vector3(x, 0.49, z)
			_frustum(leg, Vector3(0, -0.20, 0.025), 0.073, 0.044, 0.43, fur.darkened(0.26), 6)
			_ellipsoid(leg, Vector3(0, -0.43, -0.035), Vector3(0.16, 0.12, 0.20), fur.darkened(0.34))
			legs.append(leg)
	rig.set_meta("wolf_legs", legs)
	return rig


static func animate_wolf(rig: Node3D, movement: Vector2, facing: Vector2, tick: float, swing_tick: int) -> void:
	var attack := maxf(0.0, 1.0 - (tick - swing_tick) * 0.16)
	var direction := facing if attack > 0.0 else movement
	if not direction.is_zero_approx():
		rig.rotation.y = atan2(-direction.x, -direction.y)
	rig.rotation.x = -attack * 0.22
	var gait := sin(tick * 0.87) * 0.62 if movement.length_squared() > 0.0001 else 0.0
	var legs: Array = rig.get_meta("wolf_legs")
	for i: int in range(4):
		legs[i].rotation.x = gait if i == 0 or i == 3 else -gait


static func _ellipsoid(parent: Node3D, position: Vector3, axes: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 12
	shape.rings = 6
	var instance := _part(parent, shape, position, color)
	instance.scale = axes
	return instance


static func _frustum(parent: Node3D, position: Vector3, top: float, bottom: float, height: float, color: Color, sides: int = 8) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	return _part(parent, shape, position, color)


static func make_building(parent: Node3D, kind: String, size: Vector3, color: Color, level: int = 1) -> void:
	var height := size.y
	var width := size.x
	var depth := size.z
	match kind:
		"camp", "research":
			_surface(_box(parent, Vector3(0, 0.14, 0), Vector3(width, 0.28, depth), STONE), 0)
			_surface(_box(parent, Vector3(0, height * 0.37, 0), Vector3(width * 0.88, height * 0.60, depth * 0.82), Color("#927d66")), 0)
			for side: float in [-1.0, 1.0]:
				var roof := Node3D.new()
				roof.position = Vector3(side * width * 0.24, height * 0.78, 0)
				roof.rotation.z = -side * 0.48
				parent.add_child(roof)
				_surface(_box(roof, Vector3.ZERO, Vector3(width * 0.63, 0.15, depth * 1.04), color.darkened(0.16)), 2)
				for row: int in range(5):
					var z := (row - 2) * depth * 0.20
					_box(roof, Vector3(0, 0.079, z), Vector3(width * 0.64, 0.04, 0.062), color.lightened(0.10))
				_box(parent, Vector3(side * width * 0.37, height * 0.36, depth * 0.43), Vector3(0.11, height * 0.55, 0.11), TIMBER)
			_box(parent, Vector3(0, height * 0.94, 0), Vector3(width * 0.085, 0.11, depth * 1.12), TIMBER.lightened(0.19))
			_box(parent, Vector3(-width * 0.24, height * 0.91, -depth * 0.20), Vector3(0.23, 0.46, 0.22), STONE)
			_box(parent, Vector3(-width * 0.24, height * 1.035, -depth * 0.20), Vector3(0.31, 0.10, 0.29), TRIM)
			_box(parent, Vector3(0, 0.43, depth * 0.418), Vector3(width * 0.29, 0.67, 0.08), METAL)
			for side: float in [-1.0, 1.0]:
				_box(parent, Vector3(side * width * 0.29, height * 0.49, depth * 0.42), Vector3(0.29, 0.25, 0.08), TIMBER)
				_box(parent, Vector3(side * width * 0.29, height * 0.49, depth * 0.47), Vector3(0.17, 0.15, 0.04), COPPER.darkened(0.15))
				_box(parent, Vector3(side * width * 0.29, height * 0.49, depth * 0.49), Vector3(0.035, 0.18, 0.035), METAL)
				var brace := _box(parent, Vector3(side * width * 0.32, height * 0.35, -depth * 0.418), Vector3(0.095, height * 0.49, 0.085), TIMBER)
				brace.rotation.z = side * 0.44
			_box(parent, Vector3(0, 0.08, depth * 0.47), Vector3(width * 0.49, 0.16, 0.23), STONE)
			if kind == "research":
				var turret := _frustum(parent, Vector3(width * 0.25, height * 0.88, -depth * 0.27), 0.21, 0.34, height * 0.51, STONE, 6)
				_surface(turret, 0)
				_surface(_frustum(parent, Vector3(width * 0.25, height * 1.20, -depth * 0.27), 0.015, 0.28, 0.52, color, 7), 2)
				_ellipsoid(parent, Vector3(width * 0.25, height * 1.30, -depth * 0.27), Vector3(0.17, 0.19, 0.17), Color("#afc0eb"))
			else:
				_box(parent, Vector3(0, height * 0.75, depth * 0.45), Vector3(width * 0.42, 0.09, 0.15), TIMBER)
				_box(parent, Vector3(0, height * 0.62, depth * 0.50), Vector3(0.24 + level * 0.06, 0.32, 0.06), color.lightened(0.12))
		"tower", "cannon", "frost", "fire", "arcane", "poison", "watch":
			_make_tower(parent, kind, size, color, level)
		"wall":
			_box(parent, Vector3(0, 0.19, 0), Vector3(width, 0.38, depth), STONE.darkened(0.25))
			_surface(_box(parent, Vector3(0, height * 0.50, 0), Vector3(width * 0.97, height * 0.56, depth * 0.97), STONE.lerp(color, 0.57)), 0)
			for x: float in [-0.32, 0.0, 0.32]:
				_box(parent, Vector3(x * width, height * 0.86, 0), Vector3(width * 0.29, height * 0.27, depth * 0.93), TRIM.lerp(color, 0.42))
		"shop", "elf_shop":
			_box(parent, Vector3(0, 0.15, 0), Vector3(width * 1.12, 0.30, depth * 1.12), STONE)
			_surface(_box(parent, Vector3(0, 0.39, -0.08), Vector3(width, 0.54, depth * 0.72), TIMBER), 1)
			for x: float in [-0.43, 0.43]:
				for z: float in [-0.39, 0.39]:
					_box(parent, Vector3(x * width, 0.77, z * depth), Vector3(0.12, 1.06, 0.12), TIMBER)
			var roof := _box(parent, Vector3(0, 1.37, 0), Vector3(width * 1.3, 0.17, depth * 1.25), color.darkened(0.23))
			roof.rotation.x = -0.16
			for index: int in range(3):
				_box(parent, Vector3((index - 1) * width * 0.35, 1.30, depth * 0.63), Vector3(width * 0.25, 0.19, 0.09), color)
			_surface(_box(parent, Vector3(0, 0.69, depth * 0.40), Vector3(width * 1.04, 0.12, depth * 0.30), COPPER.darkened(0.23)), 1)
			_frustum(parent, Vector3(-width * 0.26, 0.82, depth * 0.36), 0.09, 0.075, 0.18, color.lightened(0.26), 8)
			_ellipsoid(parent, Vector3(width * 0.19, 0.80, depth * 0.34), Vector3(0.21, 0.14, 0.20), COPPER)
			_box(parent, Vector3(0, 1.06, depth * 0.52), Vector3(width * 0.63, 0.16, 0.05), color.darkened(0.10))
		"repair", "barracks":
			_make_engineer_barracks(parent, size, level)
			if kind == "barracks":
				_box(parent, Vector3(0, height * 0.93, depth * 0.48), Vector3(width * 0.29, 0.69, 0.08), Color("#586f9a"))
		"hunter_camp":
			_make_fortress(parent, size, level)
		"mine", "mill", "crystal":
			_box(parent, Vector3(0, 0.10, 0), Vector3(width, 0.20, depth), STONE)
			match kind:
				"mine":
					_surface(_box(parent, Vector3(0, height * 0.42, -depth * 0.10), Vector3(width * 0.82, height * 0.70, depth * 0.74), STONE.darkened(0.19)), 0)
					for rail: float in [-0.14, 0.14]:
						_box(parent, Vector3(rail, 0.19, depth * 0.31), Vector3(0.04, 0.04, depth * 0.52), METAL)
						_box(parent, Vector3(rail * 2.8, height * 0.34, depth * 0.29), Vector3(0.13, height * 0.58, 0.14), TIMBER)
					_box(parent, Vector3(0, height * 0.33, depth * 0.277), Vector3(width * 0.35, height * 0.55, 0.07), METAL)
					_box(parent, Vector3(width * 0.28, 0.33, depth * 0.35), Vector3(0.27, 0.35, 0.24), COPPER)
				"mill":
					for row: int in range(3):
						_box(parent, Vector3((row - 1) * width * 0.27, 0.28, 0), Vector3(width * 0.24, 0.25, depth * 0.79), TIMBER.lightened(row * 0.11))
					_surface(_box(parent, Vector3(0, height * 0.64, -depth * 0.16), Vector3(width * 0.90, 0.11, depth * 0.64), Color("#718765")), 2)
					for i: int in range(3):
						var log := _frustum(parent, Vector3((i - 1) * width * 0.25, 0.37, depth * 0.24), 0.115, 0.135, 0.6, TIMBER.lightened(0.19), 7)
						log.rotation.x = PI * 0.5
					_box(parent, Vector3(0, height * 0.32, -depth * 0.38), Vector3(width * 0.75, height * 0.50, 0.12), TIMBER)
				"crystal":
					for index: int in range(3):
						var shard := _box(parent, Vector3((index - 1) * width * 0.25, height * (0.34 + 0.09 * index), (index % 2) * 0.22), Vector3(0.27, height * (0.46 + 0.15 * index), 0.26), Color("#8daedc").lightened(index * 0.10))
						shard.rotation_degrees = Vector3(index * 9, 35, -24 + index * 18)


static func _make_fortress(parent: Node3D, size: Vector3, level: int) -> void:
	var width := size.x
	var depth := size.z
	var rock := Color("#62676a")
	var banner := Color("#8d3f31")
	_surface(_box(parent, Vector3(0, 0.14, 0), Vector3(width, 0.28, depth), rock.darkened(0.27)), 0)
	_surface(_box(parent, Vector3(0, 1.05, 0), Vector3(width * 0.81, 1.66, depth * 0.83), rock), 0)
	_box(parent, Vector3(0, 1.92, 0), Vector3(width * 0.86, 0.14, depth * 0.88), TRIM.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var corner := Vector3(side * width * 0.35, 0, end * depth * 0.35)
			_surface(_frustum(parent, corner + Vector3.UP * 1.27, 0.39, 0.53, 2.48, rock.darkened(0.12), 8), 0)
			_frustum(parent, corner + Vector3.UP * 2.43, 0.56, 0.43, 0.24, TRIM.darkened(0.18), 8)
			_surface(_frustum(parent, corner + Vector3.UP * 2.77, 0.035, 0.52, 0.63, banner.darkened(0.15), 8), 2)
			_box(parent, corner + Vector3(0, 1.84, end * 0.39), Vector3(0.11, 0.28, 0.05), Color("#191b1d"))
		for block: int in range(-2, 3):
			_box(parent, Vector3(block * width * 0.12, 2.06, side * depth * 0.40), Vector3(width * 0.075, 0.22, 0.22), rock.lightened(0.11))
		_box(parent, Vector3(side * 0.72, 1.17, depth * 0.43), Vector3(0.26, 0.90, 0.08), banner)
		_ellipsoid(parent, Vector3(side * 0.53, 1.30, depth * 0.47), Vector3(0.16, 0.26, 0.16), COPPER)
	_surface(_box(parent, Vector3(0, 0.86, depth * 0.423), Vector3(0.91, 1.38, 0.15), TIMBER.darkened(0.17)), 1)
	_box(parent, Vector3(0, 1.58, depth * 0.427), Vector3(1.12, 0.23, 0.23), rock.lightened(0.19))
	for bar: int in range(-2, 3):
		_box(parent, Vector3(bar * 0.16, 0.84, depth * 0.452), Vector3(0.055, 1.35, 0.055), METAL)
	for badge: int in range(level):
		_ellipsoid(parent, Vector3((badge - (level - 1) * 0.5) * 0.12, 1.61, depth * 0.47), Vector3(0.075, 0.085, 0.04), COPPER)


static func _make_engineer_barracks(parent: Node3D, size: Vector3, level: int) -> void:
	var width := size.x
	var height := size.y
	var roof := Color("#534954").lerp(Color("#695942"), (level - 1) / 3.0)
	_box(parent, Vector3(0, 0.12, 0), Vector3(width, 0.24, size.z), STONE.darkened(0.15))
	_surface(_box(parent, Vector3(0, height * 0.42, -size.z * 0.09), Vector3(width * 0.88, height * 0.76, size.z * 0.73), STONE), 0)
	for side: float in [-1.0, 1.0]:
		var half := _box(parent, Vector3(side * width * 0.24, height * 0.87, 0), Vector3(width * 0.60, 0.15, size.z * 0.95), roof)
		half.rotation.z = -side * 0.43
		_surface(half, 2)
		for z: int in range(-2, 3):
			_box(half, Vector3(0, 0.080, z * size.z * 0.175), Vector3(width * 0.61, 0.034, 0.045), roof.lightened(0.16))
		_box(parent, Vector3(side * width * 0.32, height * 0.36, size.z * 0.33), Vector3(0.14, height * 0.66, 0.14), TIMBER)
		_box(parent, Vector3(side * width * 0.24, height * 0.51, size.z * 0.282), Vector3(0.20, 0.21, 0.055), COPPER.darkened(0.13))
	_box(parent, Vector3(0, height * 0.38, size.z * 0.31), Vector3(width * 0.31, height * 0.61, 0.105), TIMBER.darkened(0.28))
	_box(parent, Vector3(0, height * 0.73, size.z * 0.34), Vector3(width * 0.42, 0.10, 0.15), COPPER)
	_box(parent, Vector3(width * 0.31, height * 0.97, -size.z * 0.26), Vector3(0.23, 0.51, 0.24), STONE.darkened(0.21))
	for stripe: int in range(level):
		_box(parent, Vector3((stripe - (level - 1) * 0.5) * 0.11, height * 0.81, size.z * 0.47), Vector3(0.056, 0.12, 0.029), COPPER.lightened(0.25))


static func make_gate(body: StaticBody3D, size: Vector3, tint: Color, level: int) -> void:
	var stage := mini(4, floori(float(level - 1) / 3.0))
	var wood := TIMBER.lerp(Color("#947049"), 0.46)
	var iron := Color("#353a3d").lerp(tint, 0.11 + stage * 0.11)
	var stone := Color("#666765").lerp(tint, 0.09 + stage * 0.06)
	var trim := TRIM.lerp(stone, 0.35)
	var hinge_z := size.z * 0.5 - 0.13
	var leaf_span := hinge_z - 0.031
	var height := size.y
	var thickness := 0.22 + stage * 0.026
	var post_top := height * 1.32 + 0.24
	body.set_meta("gate_top", post_top)
	var leaves: Array[Node3D] = []
	var pick_shapes: Array[CollisionShape3D] = []
	for side: float in [-1.0, 1.0]:
		var post_z := side * (hinge_z + 0.18)
		var post := Node3D.new()
		post.name = "LeftPost" if side < 0.0 else "RightPost"
		post.position.z = post_z
		body.add_child(post)
		_surface(_box(post, Vector3(0, -0.14, 0), Vector3(1.00, 0.54, 0.59), stone.darkened(0.26)), 0)
		_surface(_box(post, Vector3(0, height * 0.56, 0), Vector3(0.70, height * 1.45, 0.48), stone), 0)
		_box(post, Vector3(0, 0.17, 0), Vector3(0.87, 0.13, 0.56), trim)
		_box(post, Vector3(0, height * 1.27, 0), Vector3(0.85, 0.18, 0.57), trim)
		var crown := _frustum(post, Vector3(0, height * 1.32 + 0.10, 0), 0.24, 0.39, 0.19, stone.lightened(0.16), 4)
		crown.rotation.y = PI * 0.25
		_surface(crown, 0)
		if stage >= 3:
			_ellipsoid(post, Vector3(0, post_top - 0.02, 0), Vector3(0.16, 0.22, 0.16), COPPER.lerp(tint, 0.32))
		_gate_pick_shape(body, Vector3(0, post_top * 0.5, post_z), Vector3(0.91, post_top, 0.59))

		var hinge := Node3D.new()
		hinge.name = "LeftHinge" if side < 0.0 else "RightHinge"
		hinge.position.z = side * hinge_z
		body.add_child(hinge)
		leaves.append(hinge)
		for y: float in [height * 0.30, height * 0.79]:
			_frustum(post, Vector3(0, y, -side * 0.18), 0.083, 0.083, 0.30, iron, 10)
			_box(post, Vector3(0, y, -side * 0.12), Vector3(0.48, 0.15, 0.28), iron)
		_make_gate_leaf(hinge, side, leaf_span, height, thickness, wood, iron, tint, stage, level)
		var leaf_center := Vector3(0, height * 0.645, -side * leaf_span * 0.5)
		var collider := _gate_pick_shape(body, hinge.position + leaf_center, Vector3(thickness + 0.18, height * 1.17, leaf_span))
		collider.set_meta("hinge_offset", leaf_center)
		pick_shapes.append(collider)
	body.set_meta("gate_leaves", leaves)
	body.set_meta("gate_pick_shapes", pick_shapes)


static func _make_gate_leaf(hinge: Node3D, side: float, span: float, height: float, thickness: float,
		wood: Color, iron: Color, tint: Color, stage: int, level: int) -> void:
	const BOARD_COUNT := 8
	var board_width := span / BOARD_COUNT
	var board_base := 0.13
	for i: int in range(BOARD_COUNT):
		var fraction := (i + 0.5) / BOARD_COUNT
		var top := height * (0.94 + 0.26 * sin(fraction * PI * 0.5))
		var end := -side * (i + 0.5) * board_width
		var plank_color := wood.lightened(float(i % 3) * 0.061)
		_surface(_box(hinge, Vector3(0, (top + board_base) * 0.5, end),
			Vector3(thickness, top - board_base, board_width - 0.012), plank_color), 1)
		var cap := _box(hinge, Vector3(0, top, end), Vector3(thickness + 0.075, 0.085, board_width + 0.014), iron)
		var slope := height * 0.26 * PI * 0.5 * cos(fraction * PI * 0.5) / span
		cap.rotation.x = atan(slope) * side
	var stile_height := height * 1.09
	_surface(_box(hinge, Vector3(0, stile_height * 0.5 + 0.13, -side * (span - 0.065)),
		Vector3(thickness + 0.06, stile_height, 0.13), wood.darkened(0.24)), 1)
	var middle := -side * span * 0.5
	for face: float in [-1.0, 1.0]:
		var surface := face * (thickness * 0.5 + 0.034)
		var brace := _box(hinge, Vector3(surface, height * 0.57, middle), Vector3(0.072, 0.121, Vector2(span * 0.78, height * 0.43).length()), iron)
		brace.rotation.x = atan2(height * 0.43 * side, span * 0.78)
		for rail: float in [0.30, 0.79]:
			_box(hinge, Vector3(surface, height * rail, middle), Vector3(0.088, 0.135 + stage * 0.012, span), iron)
		if stage >= 2:
			_box(hinge, Vector3(surface, 0.27, middle), Vector3(0.105, 0.24, span - 0.08), iron.lightened(0.06))
		for rivet: int in range(level + 2):
			var z := -side * lerpf(0.19, span - 0.17, float(rivet) / (level + 1))
			var y := height * (0.30 if rivet % 2 == 0 else 0.79)
			_ellipsoid(hinge, Vector3(surface + face * 0.047, y, z), Vector3(0.045, 0.05, 0.05), TRIM.lerp(iron, 0.36))
		var handle_z := -side * (span - 0.30)
		var handle_y := height * 0.64
		var handle_color := COPPER.lerp(tint, 0.22) if stage >= 3 else TRIM.lerp(iron, 0.60)
		_box(hinge, Vector3(surface, handle_y, handle_z), Vector3(0.076, 0.29, 0.23), iron.darkened(0.15))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.070
		ring.outer_radius = 0.106
		ring.rings = 16
		ring.ring_segments = 8
		_part(hinge, ring, Vector3(surface + face * 0.071, handle_y - 0.04, handle_z), handle_color).rotation.z = PI * 0.5


static func _gate_pick_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = center
	body.add_child(collider)
	return collider


static func pose_gate(body: StaticBody3D, opening: float) -> void:
	body.set_meta("gate_opening", opening)
	var direction := float(body.get_meta("gate_swing_direction", 1.0))
	var leaves: Array[Node3D] = body.get_meta("gate_leaves")
	var pick_shapes: Array[CollisionShape3D] = body.get_meta("gate_pick_shapes")
	for i: int in range(leaves.size()):
		var hinge := leaves[i]
		var collider := pick_shapes[i]
		var side := -1.0 if i == 0 else 1.0
		var angle := -side * direction * (PI * 0.489) * opening
		hinge.rotation.y = angle
		collider.rotation.y = angle
		var offset: Vector3 = collider.get_meta("hinge_offset")
		collider.position = hinge.position + offset.rotated(Vector3.UP, angle)


static func _make_tower(parent: Node3D, kind: String, size: Vector3, color: Color, level: int) -> void:
	var height := size.y
	var width := size.x
	var stone := STONE.lerp(color, 0.10 + level * 0.06)
	_frustum(parent, Vector3(0, 0.19, 0), width * 0.49, width * 0.57, 0.38, STONE, 8)
	_surface(_frustum(parent, Vector3(0, height * 0.45, 0), width * 0.34, width * 0.44, height * 0.77, stone.darkened(0.19), 8), 0)
	for side: float in [-1.0, 1.0]:
		_box(parent, Vector3(0, height * 0.56, side * width * 0.37), Vector3(width * 0.19, height * 0.17, 0.06), TRIM.darkened(0.18))
		_box(parent, Vector3(0, height * 0.56, side * width * 0.40), Vector3(width * 0.073, height * 0.13, 0.045), Color("#253239"))
	var tier := 1 + ((level - 1) >> 1)
	for i: int in range(level + 1):
		var y := height * lerpf(0.22, 0.72, float(i) / level)
		_frustum(parent, Vector3(0, y, 0), width * 0.41, width * 0.42, 0.065, TRIM if i == level else stone, 8)
	_frustum(parent, Vector3(0, height * 0.81, 0), width * 0.59, width * 0.35, height * 0.18, stone, 8)
	for side_x: float in [-1.0, 1.0]:
		for side_z: float in [-1.0, 1.0]:
			_box(parent, Vector3(side_x * width * 0.31, height * 0.87, side_z * width * 0.31), Vector3(width * 0.23, 0.19 + tier * 0.10, width * 0.23), color.darkened(0.19))
			if level >= 3:
				_frustum(parent, Vector3(side_x * width * 0.31, height * 0.41, side_z * width * 0.31), width * 0.066, width * 0.133, height * 0.64, stone.lightened(0.16), 5)
	if kind == "tower" or kind == "cannon":
		var weapon := Node3D.new()
		weapon.name = "TowerWeapon"
		weapon.position.y = height * 0.92
		parent.add_child(weapon)
		if kind == "cannon":
			_frustum(weapon, Vector3(0, 0.027, -0.13), 0.125 + tier * 0.022, 0.17 + tier * 0.021, 0.58, METAL).rotation.x = -PI * 0.5
			_frustum(weapon, Vector3(0, 0.027, -0.414), 0.134 + tier * 0.022, 0.134 + tier * 0.022, 0.057, TRIM).rotation.x = PI * 0.5
			_ellipsoid(weapon, Vector3(0, 0.027, -0.446), Vector3(0.16, 0.16, 0.022), Color("#192424"))
		else:
			for side: float in [-1.0, 1.0]:
				var bow := _box(weapon, Vector3(side * 0.17, 0.018, -0.065), Vector3(0.29 + tier * 0.05, 0.073, 0.10), COPPER)
				bow.rotation.y = side * 0.45
			_box(weapon, Vector3(0, 0.045, -0.07), Vector3(0.094, 0.078, 0.57), METAL)
	elif kind == "watch":
		_frustum(parent, Vector3(0, height * 0.99, 0), 0.06, width * 0.53, 0.42 + tier * 0.065, METAL, 6)
		_ellipsoid(parent, Vector3(0, height * 1.13, 0), Vector3(0.22, 0.2, 0.22) * (1.0 + tier * 0.14), Color("#e1d087"))
	else:
		var crystal := _frustum(parent, Vector3(0, height * 0.97, 0), 0.0, 0.14 + tier * 0.037, 0.28 + tier * 0.10, color.lightened(0.32), 5)
		crystal.name = "TowerCrystal"
		crystal.rotation.z = 0.19
		for i: int in range(tier):
			var angle := TAU * i / tier
			var ornament := _frustum(parent, Vector3(sin(angle) * 0.27, height * 0.92, cos(angle) * 0.27), 0.0, 0.067, 0.27, color, 5)
			ornament.rotation.z = sin(angle) * -0.35


static func make_lumber_load(rig: Node3D) -> Node3D:
	var cargo := Node3D.new()
	var torso: Node3D = rig.get_meta("torso")
	torso.add_child(cargo)
	cargo.position = Vector3(0, 0.10, 0.20)
	for y: float in [-0.085, 0.0, 0.085]:
		var log := _frustum(cargo, Vector3(0, y, 0.0), 0.046, 0.054, 0.39, TIMBER.lightened(0.12))
		log.rotation.z = PI * 0.5
		for x: float in [-0.18, 0.18]:
			_frustum(cargo, Vector3(x, y, 0), 0.043, 0.043, 0.025, Color("#b88c58")).rotation.z = PI * 0.5
	return cargo


static func make_stump(parent: Node3D) -> void:
	_frustum(parent, Vector3.UP * 0.14, 0.16, 0.23, 0.28, TIMBER, 9)
	_frustum(parent, Vector3.UP * 0.28, 0.153, 0.153, 0.027, Color("#bf9b68"), 9)
	_frustum(parent, Vector3.UP * 0.295, 0.087, 0.087, 0.009, Color("#a17a53"), 9)


static func make_construction_marker(parent: Node3D, size: Vector2) -> Node3D:
	var marker := Node3D.new()
	parent.add_child(marker)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.42, 0.42]:
			_box(marker, Vector3(x * size.x, 0.15, z * size.y), Vector3(0.16, 0.35, 0.16), COPPER)
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.25
	label.font_size = 34
	label.outline_size = 9
	label.modulate = Color("#ffe0a3")
	marker.add_child(label)
	marker.set_meta("progress", label)
	var frame := _box(marker, Vector3(0, 0.055, 0), Vector3(size.x * 0.72, 0.1, size.y * 0.72), TIMBER)
	marker.set_meta("frame", frame)
	return marker


static func update_construction_marker(marker: Node3D, progress: float) -> void:
	var label: Label3D = marker.get_meta("progress")
	label.text = "%d%%" % roundi(progress * 100) if progress > 0.0 else "В пути"
	var frame: MeshInstance3D = marker.get_meta("frame")
	frame.scale.y = 1.0 + 4.0 * progress
	frame.position.y = 0.05 * frame.scale.y


static func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, mesh, position, color)


static func _part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


static func _surface(part: MeshInstance3D, surface_kind: int) -> void:
	var base: StandardMaterial3D = part.material_override
	var color := base.albedo_color
	var key := "%d:%s" % [surface_kind, color.to_html()]
	if not _building_materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = BUILDING_SURFACE
		material.set_shader_parameter("surface_tint", color)
		material.set_shader_parameter("surface_kind", surface_kind)
		_building_materials[key] = material
	part.material_override = _building_materials[key]


static func tint_memory(node: Node) -> void:
	if node is MeshInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var muted := StandardMaterial3D.new()
		muted.albedo_color = Color(0.48, 0.57, 0.63, 0.74)
		muted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = muted
	for child: Node in node.get_children():
		tint_memory(child)


static func mark_shop(parent: Node3D, title: String, color: Color) -> void:
	var sign := _world_label(title, color.lightened(0.35), 28)
	sign.position.y = 2.15
	parent.add_child(sign)


static func make_outpost(parent: Node3D, center: Vector3, radius: float) -> void:
	var base := Node3D.new()
	base.position = center
	parent.add_child(base)
	var floor_tiles := CylinderMesh.new()
	floor_tiles.top_radius = radius
	floor_tiles.bottom_radius = radius
	floor_tiles.height = 0.075
	floor_tiles.radial_segments = 24
	var stone := MeshInstance3D.new()
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Color("#4e605d")
	stone.mesh = floor_tiles
	stone.material_override = stone_material
	stone.position.y = -0.01
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(stone)
	for axis: int in range(2):
		for index: int in range(-3, 4):
			var offset := float(index) * radius * 0.22
			var length := sqrt(radius * radius - offset * offset) * 1.72
			var position := Vector3(offset, 0.028, 0) if axis == 0 else Vector3(0, 0.028, offset)
			var cuts := Vector3(0.025, 0.010, length) if axis == 0 else Vector3(length, 0.010, 0.025)
			_box(base, position, cuts, Color("#40524f"))

	var circle := TorusMesh.new()
	circle.inner_radius = radius - 0.10
	circle.outer_radius = radius
	circle.ring_segments = 48
	circle.rings = 12
	var trim := MeshInstance3D.new()
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color = Color("#8fd2ad")
	trim.mesh = circle
	trim.material_override = tint
	trim.position.y = 0.065
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(trim)

	var glow := Color("#8bd4ab")
	_make_campfire(base)
	for side: float in [-1.0, 1.0]:
		var x := side * radius * 0.73
		var z := -radius * 0.5
		_box(base, Vector3(x, 0.28, z), Vector3(0.39, 0.56, 0.39), STONE)
		_box(base, Vector3(x, 0.57, z), Vector3(0.25, 0.11, 0.25), glow)
	var label := _world_label("Лагерь тролля", Color("#c0e2c9"), 27)
	label.position = Vector3(0, 0.34, -radius * 0.62)
	base.add_child(label)


static func _make_campfire(parent: Node3D) -> void:
	var pit := Node3D.new()
	pit.name = "Campfire"
	parent.add_child(pit)
	for i: int in range(10):
		var angle := TAU * i / 10.0
		var point := Vector3(sin(angle) * 0.61, 0.13, cos(angle) * 0.61)
		var stone := _ellipsoid(pit, point, Vector3(0.36, 0.27 + 0.034 * (i % 3), 0.27), STONE.darkened(0.24))
		stone.rotation.y = angle
	for i: int in range(4):
		var log := _frustum(pit, Vector3(0, 0.18 + 0.022 * i, 0), 0.093, 0.111, 1.04, TIMBER.darkened(0.44))
		log.rotation = Vector3(PI * 0.5, i * TAU / 4.0 + 0.29 * i, 0)
	var flames: Array[Node3D] = []
	for i: int in range(5):
		var angle := TAU * i / 5.0
		var pivot := Node3D.new()
		pivot.position = Vector3(cos(angle) * 0.19, 0.24, sin(angle) * 0.19)
		pit.add_child(pivot)
		var color := Color("#ff8c24") if i % 2 == 0 else Color("#ffc95d")
		var tongue := _frustum(pivot, Vector3.UP * 0.39, 0.016, 0.21, 0.86, color, 6)
		var material: StandardMaterial3D = tongue.material_override
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.8
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(pivot)
	var light := OmniLight3D.new()
	light.position = Vector3.UP * 0.75
	light.light_color = Color("#ffa759")
	light.omni_range = 6.0
	pit.add_child(light)
	var pulse := pit.create_tween().set_loops()
	pulse.tween_method(func(phase: float) -> void:
		for i: int in range(flames.size()):
			var wave := phase * (2 + i % 3) + float(i)
			flames[i].scale.y = 0.82 + sin(wave) * 0.23 + sin(wave * 2.0) * 0.15
			flames[i].rotation.z = cos(wave) * 0.18
		light.light_energy = 2.4 + sin(phase * 5.0) * 0.38 + cos(phase * 9.0) * 0.16,
		0.0, TAU, 1.85)


static func _world_label(text: String, color: Color, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = font_size
	label.outline_size = 8
	label.pixel_size = 0.011
	label.modulate = color
	label.no_depth_test = false
	return label


static func animate_swing(rig: Node3D, direction: Vector2, phase: float, impact: float) -> void:
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var torso: Node3D = rig.get_meta("torso")
	var legs: Array = rig.get_meta("legs")
	var windup := smoothstep(0.0, impact * 0.72, phase)
	var strike := smoothstep(impact * 0.72, impact, phase)
	var recover := smoothstep(impact, 1.0, phase)
	var pull := windup * (1.0 - strike)
	var follow := strike * (1.0 - recover)
	if not direction.is_zero_approx():
		rig.rotation.y = atan2(-direction.x, -direction.y)
	torso.rotation = Vector3(0.27 * follow - 0.18 * pull, -0.54 * pull + 0.59 * follow, -0.10 * pull)
	torso.position.y -= 0.05 * follow
	arms[1].rotation = Vector3(-2.28 * pull + 0.71 * follow, 0.28 * pull, -0.39 * pull)
	arms[0].rotation.x = 0.42 * pull - 0.64 * follow
	elbows[1].rotation.x = -0.24 - 0.89 * pull - 0.21 * follow
	legs[0].rotation.x = -0.32 * follow
	legs[1].rotation.x = 0.29 * follow


static func animate_tower(parent: Node3D, target: Variant, phase: float, recoil: float) -> void:
	var crystal := parent.get_node_or_null("TowerCrystal") as Node3D
	if crystal != null:
		crystal.rotation.y = phase * 0.055
		crystal.scale = Vector3.ONE * (1.0 + 0.22 * recoil)
	var weapon := parent.get_node_or_null("TowerWeapon") as Node3D
	if weapon != null:
		if target is Vector3:
			var local := parent.to_local(target)
			weapon.rotation.y = atan2(-local.x, -local.z)
		weapon.rotation.x = recoil * 0.23
