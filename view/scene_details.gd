extends RefCounted

const TIMBER := Color("#513b2e")
const STONE := Color("#687677")
const TRIM := Color("#a3a79a")
const METAL := Color("#34494b")
const COPPER := Color("#e1ad63")


static func make_unit(parent: Node3D, height: float, team: Color, hunter: bool) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	rig.scale = Vector3.ONE * height
	var width := 0.56 if hunter else 0.38
	var skin := Color("#a8916c") if hunter else Color("#ccb28b")
	var stride: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * width * 0.24, 0.37, 0)
		rig.add_child(leg)
		_box(leg, Vector3(0, -0.16, -0.035), Vector3(width * 0.32, 0.38, width * 0.52), METAL)
		stride.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * width * 0.59, 0.69, 0)
		rig.add_child(arm)
		_box(arm, Vector3(0, -0.13, 0), Vector3(width * 0.25, 0.31, width * 0.37), skin)
		_box(arm, Vector3.ZERO, Vector3(width * 0.32, 0.12, width * 0.48), team.darkened(0.27))
		stride.append(arm)
	_box(rig, Vector3(0, 0.55, 0), Vector3(width, 0.42, width * 0.66), team.darkened(0.28))
	_box(rig, Vector3(0, 0.42, 0), Vector3(width * 1.02, 0.065, width * 0.74), TIMBER)
	_box(rig, Vector3(0, 0.83, 0), Vector3(width * 0.64, 0.24, width * 0.68), skin)
	_box(rig, Vector3(0, 0.93, 0.035), Vector3(width * 0.74, 0.11, width * 0.85), METAL)
	_box(rig, Vector3(0, 0.98, 0.025), Vector3(width * 0.28, 0.038, width * 0.67), team.darkened(0.18))
	_box(rig, Vector3(0, 0.42, -width * 0.385), Vector3(width * 0.18, 0.055, 0.024), COPPER)
	_box(rig, Vector3(0, 0.59, width * 0.34), Vector3(width * 0.58, 0.28, 0.035), team)
	rig.set_meta("stride", stride)
	return rig


static func animate_unit(rig: Node3D, movement: Vector2, work_direction: Vector2, tick: float) -> void:
	var moving := not movement.is_zero_approx()
	var heading := movement if moving else work_direction
	if not heading.is_zero_approx():
		rig.rotation.y = atan2(-heading.x, -heading.y)
	var stride: Array = rig.get_meta("stride")
	var phase := sin(tick * 0.48) * 0.55 if moving else 0.0
	for index: int in range(stride.size()):
		stride[index].rotation.x = phase if index == 0 or index == 3 else -phase
	if not moving and not work_direction.is_zero_approx():
		stride[3].rotation.x = -0.7 + sin(tick * 0.6) * 0.55


static func make_building(parent: Node3D, kind: String, size: Vector3, color: Color) -> void:
	var height := size.y
	var width := size.x
	var depth := size.z
	match kind:
		"camp", "research":
			_box(parent, Vector3(0, 0.12, 0), Vector3(width, 0.24, depth), STONE)
			_box(parent, Vector3(0, height * 0.36, 0), Vector3(width * 0.88, height * 0.55, depth * 0.82), TIMBER.lightened(0.10))
			for side: float in [-1.0, 1.0]:
				var roof := Node3D.new()
				roof.position = Vector3(side * width * 0.24, height * 0.78, 0)
				roof.rotation.z = -side * 0.48
				parent.add_child(roof)
				_box(roof, Vector3.ZERO, Vector3(width * 0.63, 0.15, depth * 1.04), color.darkened(0.16))
				for row: int in range(5):
					var z := (row - 2) * depth * 0.20
					_box(roof, Vector3(0, 0.079, z), Vector3(width * 0.64, 0.04, 0.062), color.lightened(0.10))
				_box(parent, Vector3(side * width * 0.37, height * 0.36, depth * 0.43), Vector3(0.11, height * 0.55, 0.11), TIMBER)
			_box(parent, Vector3(0, height * 0.94, 0), Vector3(width * 0.085, 0.11, depth * 1.12), TIMBER.lightened(0.19))
			_box(parent, Vector3(-width * 0.24, height * 0.91, -depth * 0.20), Vector3(0.23, 0.46, 0.22), STONE)
			_box(parent, Vector3(-width * 0.24, height * 1.035, -depth * 0.20), Vector3(0.31, 0.10, 0.29), TRIM)
			_box(parent, Vector3(0, 0.43, depth * 0.418), Vector3(width * 0.29, 0.67, 0.08), METAL)
			_box(parent, Vector3(width * 0.26, height * 0.51, depth * 0.43), Vector3(0.21, 0.2, 0.06), COPPER)
		"tower", "cannon", "frost", "fire", "arcane", "poison", "watch":
			_box(parent, Vector3(0, 0.19, 0), Vector3(width, 0.38, depth), STONE)
			_box(parent, Vector3(0, height * 0.48, 0), Vector3(width * 0.73, height * 0.83, depth * 0.73), STONE.darkened(0.18))
			_box(parent, Vector3(0, height * 0.86, 0), Vector3(width, 0.24, depth), TRIM)
			for x: float in [-0.33, 0.33]:
				for z: float in [-0.33, 0.33]:
					_box(parent, Vector3(x * width, height * 0.95, z * depth), Vector3(width * 0.26, 0.3, depth * 0.26), color.darkened(0.14))
			_box(parent, Vector3(0, height * 0.7, depth * 0.375), Vector3(width * 0.37, 0.48, 0.06), color)
			_box(parent, Vector3(0, height * 0.7, depth * 0.412), Vector3(width * 0.13, 0.14, 0.024), COPPER)
			for level: float in [0.30, 0.54]:
				_box(parent, Vector3(0, height * level, 0), Vector3(width * 0.78, 0.065, depth * 0.78), STONE.lightened(0.13))
		"wall":
			_box(parent, Vector3(0, 0.19, 0), Vector3(width, 0.38, depth), STONE.darkened(0.25))
			_box(parent, Vector3(0, height * 0.50, 0), Vector3(width * 0.97, height * 0.56, depth * 0.97), STONE.lerp(color, 0.57))
			for x: float in [-0.32, 0.0, 0.32]:
				_box(parent, Vector3(x * width, height * 0.86, 0), Vector3(width * 0.29, height * 0.27, depth * 0.93), TRIM.lerp(color, 0.42))
		"gate":
			_box(parent, Vector3(0, height * 0.45, 0), Vector3(width * 0.82, height * 0.78, depth), TIMBER)
			for index: int in range(7):
				var z := (float(index) - 3.0) * depth / 7.0
				_box(parent, Vector3(0, height * 0.47, z), Vector3(width * 0.88, height * 0.84, depth * 0.115), color.darkened(0.24))
			for y: float in [0.18, 0.82]:
				_box(parent, Vector3(0, height * y, 0), Vector3(width * 0.96, 0.12, depth), METAL)
		"shop", "elf_shop":
			_box(parent, Vector3(0, 0.15, 0), Vector3(width * 1.12, 0.30, depth * 1.12), STONE)
			_box(parent, Vector3(0, 0.39, -0.08), Vector3(width, 0.54, depth * 0.72), TIMBER)
			for x: float in [-0.43, 0.43]:
				for z: float in [-0.39, 0.39]:
					_box(parent, Vector3(x * width, 0.77, z * depth), Vector3(0.12, 1.06, 0.12), TIMBER)
			var roof := _box(parent, Vector3(0, 1.37, 0), Vector3(width * 1.3, 0.17, depth * 1.25), color.darkened(0.23))
			roof.rotation.x = -0.16
			for index: int in range(3):
				_box(parent, Vector3((index - 1) * width * 0.35, 1.30, depth * 0.63), Vector3(width * 0.25, 0.19, 0.09), color)
			_box(parent, Vector3(0, 0.69, depth * 0.40), Vector3(width * 1.04, 0.12, depth * 0.30), COPPER.darkened(0.23))
		"mine", "mill", "crystal", "repair":
			_box(parent, Vector3(0, 0.10, 0), Vector3(width, 0.20, depth), STONE)
			match kind:
				"mine":
					_box(parent, Vector3(0, height * 0.42, -depth * 0.10), Vector3(width * 0.82, height * 0.70, depth * 0.74), STONE.darkened(0.19))
					_box(parent, Vector3(0, height * 0.33, depth * 0.277), Vector3(width * 0.35, height * 0.55, 0.07), METAL)
					_box(parent, Vector3(width * 0.28, 0.33, depth * 0.35), Vector3(0.27, 0.35, 0.24), COPPER)
				"mill":
					for row: int in range(3):
						_box(parent, Vector3((row - 1) * width * 0.27, 0.28, 0), Vector3(width * 0.24, 0.25, depth * 0.79), TIMBER.lightened(row * 0.11))
					_box(parent, Vector3(0, height * 0.52, -depth * 0.16), Vector3(width * 0.90, 0.11, depth * 0.62), Color("#7f9e74"))
					_box(parent, Vector3(0, height * 0.32, -depth * 0.38), Vector3(width * 0.75, height * 0.50, 0.12), TIMBER)
				"crystal":
					for index: int in range(3):
						var shard := _box(parent, Vector3((index - 1) * width * 0.25, height * (0.34 + 0.09 * index), (index % 2) * 0.22), Vector3(0.27, height * (0.46 + 0.15 * index), 0.26), Color("#8daedc").lightened(index * 0.10))
						shard.rotation_degrees = Vector3(index * 9, 35, -24 + index * 18)
				"repair":
					_box(parent, Vector3(-width * 0.30, height * 0.40, 0), Vector3(0.16, height * 0.72, 0.20), TIMBER)
					_box(parent, Vector3(0, height * 0.75, 0), Vector3(width * 0.82, 0.14, 0.18), COPPER)
					_box(parent, Vector3(width * 0.22, height * 0.52, 0), Vector3(0.07, height * 0.36, 0.08), METAL)
					_box(parent, Vector3(width * 0.22, height * 0.27, 0), Vector3(0.22, 0.15, 0.19), METAL)
		"tree":
			_box(parent, Vector3(0, 0.66, 0), Vector3(0.17, 1.32, 0.17), TIMBER)
			_box(parent, Vector3(0, 0.07, 0), Vector3(0.25, 0.14, 0.25), TIMBER.darkened(0.16))
			for tier: int in range(4):
				var crown := CylinderMesh.new()
				crown.top_radius = 0.0
				crown.bottom_radius = 0.52 - tier * 0.091
				crown.height = 0.76 - tier * 0.03
				crown.radial_segments = 7
				var leaves := MeshInstance3D.new()
				var foliage := StandardMaterial3D.new()
				foliage.albedo_color = color.lightened(tier * 0.06)
				leaves.mesh = crown
				leaves.material_override = foliage
				leaves.position = Vector3(sin(tier * 2.6) * 0.056, 0.85 + tier * 0.31, cos(tier * 2.6) * 0.042)
				leaves.rotation.y = tier * 0.43
				parent.add_child(leaves)
		"plug":
			var rock := _box(parent, Vector3(0, height * 0.4, 0), Vector3(width * 0.8, height * 0.8, depth * 0.8), STONE)
			rock.rotation.y = PI * 0.12
			_box(parent, Vector3(0, height * 0.45, 0), Vector3(width * 0.94, 0.12, depth * 0.78), color.darkened(0.24))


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
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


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
	_box(base, Vector3(0, 0.12, 0), Vector3(0.75, 0.13, 0.28), glow)
	_box(base, Vector3(0, 0.12, 0), Vector3(0.28, 0.13, 0.75), glow)
	for side: float in [-1.0, 1.0]:
		var x := side * radius * 0.73
		var z := -radius * 0.5
		_box(base, Vector3(x, 0.28, z), Vector3(0.39, 0.56, 0.39), STONE)
		_box(base, Vector3(x, 0.57, z), Vector3(0.25, 0.11, 0.25), glow)
	var label := _world_label("Лагерь тролля", Color("#c0e2c9"), 27)
	label.position = Vector3(0, 0.34, -radius * 0.62)
	base.add_child(label)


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
	var stride: Array = rig.get_meta("stride")
	var strike_start := impact * 0.7
	var arm_angle: float
	var twist: float
	if phase < strike_start:
		var windup := smoothstep(0.0, strike_start, phase)
		arm_angle = lerpf(0.0, -2.05, windup)
		twist = lerpf(0.0, -0.52, windup)
	elif phase < impact:
		var strike := smoothstep(strike_start, impact, phase)
		arm_angle = lerpf(-2.05, 0.86, strike)
		twist = lerpf(-0.52, 0.43, strike)
	else:
		var recovery := smoothstep(impact, 1.0, phase)
		arm_angle = lerpf(0.86, 0.0, recovery)
		twist = lerpf(0.43, 0.0, recovery)
	rig.rotation.y = atan2(-direction.x, -direction.y) + twist
	stride[3].rotation.x = arm_angle
	stride[1].rotation.x = arm_angle * 0.26


static func add_tower_crystal(parent: Node3D, height: float, tint: Color) -> void:
	var crystal := _box(parent, Vector3(0, height + 0.08, 0), Vector3(0.34, 0.34, 0.34), tint)
	crystal.rotation_degrees = Vector3(25, 35, 42)
