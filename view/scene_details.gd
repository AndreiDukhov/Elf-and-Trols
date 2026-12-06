extends RefCounted

const TIMBER := Color("#513b2e")
const STONE := Color("#687677")
const TRIM := Color("#a3a79a")
const METAL := Color("#34494b")
const COPPER := Color("#e1ad63")
const BUILDING_SURFACE := preload("res://view/building_surface.gdshader")
const ElfAppearance := preload("res://data/elf_appearance.gd")
static var _building_materials: Dictionary = {}


static func make_unit(parent: Node3D, height: float, team: Color, hunter: bool, appearance: Dictionary = {}) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	rig.scale = Vector3.ONE * height
	rig.rotation.y = PI
	var torso := Node3D.new()
	torso.position.y = 0.43
	rig.add_child(torso)
	var width := 0.61 if hunter else 0.37
	var skin := Color("#91a06a") if hunter else Color("#d8b293")
	var leather := Color("#564138") if hunter else Color("#66503e")
	var cloth := team.darkened(0.34)
	var look := ElfAppearance.normalize(appearance) if not hunter and not appearance.is_empty() else {}
	if not look.is_empty():
		skin = ElfAppearance.color("skin", look["skin"])
		cloth = ElfAppearance.color("cloth", look["cloth"]).darkened(0.12)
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
		_ellipsoid(arm, Vector3(0, -0.03, 0), Vector3(width * 0.43, 0.16, width * 0.51), TRIM if not hunter and side > 0 else cloth)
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
		_troll_features(head, torso, skin)
		_ellipsoid(head, Vector3(0, -0.071, -0.081), Vector3(0.278, 0.12, 0.204), skin.darkened(0.11))
		_ellipsoid(head, Vector3(0, 0.084, 0.026), Vector3(0.31, 0.15, 0.311), leather.darkened(0.25))
		_box(head, Vector3(0, -0.022, -0.18), Vector3(0.072, 0.075, 0.07), skin.lightened(0.13))
		for side: float in [-1.0, 1.0]:
			var tusk := _frustum(head, Vector3(side * 0.098, -0.039, -0.163), 0.003, 0.029, 0.124, Color("#efdeaf"))
			tusk.rotation.z = -side * 0.19
			_box(head, Vector3(side * 0.068, 0.035, -0.156), Vector3(0.033, 0.022, 0.027), Color("#ffcb77"))
	else:
		if look.is_empty():
			_ellipsoid(head, Vector3(0, 0.061, 0.037), Vector3(width * 0.84, 0.23, 0.28), team.darkened(0.40))
			_frustum(head, Vector3(0, 0.143, 0.072), 0.018, 0.107, 0.11, cloth).rotation.x = 0.57
		for side: float in [-1.0, 1.0]:
			_ellipsoid(head, Vector3(side * 0.102, -0.012, -0.008), Vector3(0.041, 0.066, 0.043), skin)
			_ellipsoid(head, Vector3(side * 0.120, -0.008, -0.010), Vector3(0.009, 0.039, 0.022), skin.darkened(0.15))
			if look.is_empty():
				_box(head, Vector3(side * 0.051, 0.014, -0.105), Vector3(0.026, 0.019, 0.021), METAL)
		if look.is_empty():
			var cape := _frustum(torso, Vector3(0, 0.07, 0.131), 0.124, 0.155, 0.29, team)
			cape.scale = Vector3(1.3, 1, 0.24)
			cape.rotation.x = -0.13
		else:
			_dress_human(torso, head, width, skin, team, look)
			rig.set_meta("appearance", look)
		_frustum(elbows[1], Vector3(0, -0.14, -0.135), 0.015, 0.017, 0.27, TIMBER).rotation.x = PI * 0.5
		_box(elbows[1], Vector3(0, -0.143, -0.238), Vector3(0.111, 0.108, 0.063), TRIM)
	bind_unit_pose(rig, torso, legs, knees, arms, elbows, 1.0 if hunter else 0.72)
	return rig


static func _troll_features(head: Node3D, torso: Node3D, skin: Color) -> void:
	var mane := Color("#6a352d")
	for i: int in range(5):
		var crest := _frustum(head, Vector3(0, 0.145 - i * 0.009, -0.055 + i * 0.051), 0.004, 0.050, 0.15 - i * 0.010, mane.lightened(i * 0.035), 5)
		crest.rotation.x = 0.48 + i * 0.08
	for side: int in [-1, 1]:
		var ear := _frustum(head, Vector3(side * 0.170, 0.040, 0.004), 0.004, 0.047, 0.133, skin.darkened(0.07), 5)
		ear.rotation.z = -side * 1.03
		var brow := _ellipsoid(head, Vector3(side * 0.071, 0.061, -0.149), Vector3(0.119, 0.043, 0.055), skin.darkened(0.16))
		brow.rotation.z = side * 0.26
		_ellipsoid(head, Vector3(side * 0.111, -0.010, -0.132), Vector3(0.088, 0.073, 0.076), skin)
		for i: int in range(2):
			var paint := _box(head, Vector3(side * (0.117 - i * 0.026), -0.010 + i * 0.005, -0.164), Vector3(0.012, 0.057, 0.010), Color("#944a38"))
			paint.rotation.z = -side * 0.41
		var tooth := _frustum(torso, Vector3(side * 0.110, 0.264, -0.150), 0.023, 0.002, 0.072, Color("#dac39a"), 6)
		tooth.rotation.z = side * 0.29


static func bind_unit_pose(rig: Node3D, torso: Node3D, legs: Array[Node3D], knees: Array[Node3D],
		arms: Array[Node3D], elbows: Array[Node3D], weight: float) -> void:
	rig.set_meta("legs", legs)
	rig.set_meta("knees", knees)
	rig.set_meta("arms", arms)
	rig.set_meta("elbows", elbows)
	rig.set_meta("torso", torso)
	rig.set_meta("torso_height", torso.position.y)
	rig.set_meta("gait", 0.0)
	rig.set_meta("stride_weight", 0.0)
	rig.set_meta("pose_tick", 0.0)
	rig.set_meta("weight", weight)


static func _dress_human(torso: Node3D, head: Node3D, width: float, skin: Color, team: Color, look: Dictionary) -> void:
	var hair := ElfAppearance.color("hair_color", look["hair_color"])
	var eyes := ElfAppearance.color("eyes", look["eyes"])
	var cloth := ElfAppearance.color("cloth", look["cloth"])
	_ellipsoid(head, Vector3(0, 0.091, 0.040), Vector3(width * 0.87, 0.169, 0.291), hair)
	match int(look["hair"]):
		0:
			_ellipsoid(head, Vector3(0, -0.003, 0.087), Vector3(0.25, 0.25, 0.15), hair.darkened(0.15))
			for side: float in [-1.0, 1.0]:
				_ellipsoid(head, Vector3(side * 0.102, -0.027, 0.048), Vector3(0.058, 0.172, 0.092), hair)
		1:
			_ellipsoid(head, Vector3(0, 0.056, 0.155), Vector3(0.086, 0.094, 0.083), Color("#bf9561"))
			var tail := _ellipsoid(head, Vector3(0, -0.055, 0.179), Vector3(0.088, 0.209, 0.10), hair)
			tail.rotation.x = -0.38
		2:
			_ellipsoid(head, Vector3(0.022, 0.109, -0.063), Vector3(0.164, 0.055, 0.13), hair)
	var nose := _ellipsoid(head, Vector3(0, -0.018, -0.109), Vector3(0.038, 0.049, 0.034), skin.lightened(0.07))
	nose.rotation.x = -0.16
	for side: float in [-1.0, 1.0]:
		var x := side * 0.052
		_ellipsoid(head, Vector3(x, 0.013, -0.095), Vector3(0.050, 0.028, 0.020), Color("#fff3e1"))
		_ellipsoid(head, Vector3(x, 0.013, -0.106), Vector3(0.025, 0.026, 0.015), eyes)
		_ellipsoid(head, Vector3(x, 0.012, -0.114), Vector3(0.011, 0.019, 0.009), Color("#242228"))
		var brow := _box(head, Vector3(x, 0.037, -0.099), Vector3(0.051, 0.010, 0.009), hair.darkened(0.22))
		brow.rotation.z = side * 0.12
	_box(head, Vector3(0, -0.057, -0.098), Vector3(0.047, 0.006, 0.012), skin.darkened(0.37))
	match int(look["outfit"]):
		0:
			_box(torso, Vector3(0, 0.10, -0.114), Vector3(0.029, 0.245, 0.020), cloth.lightened(0.37))
			for x: float in [-0.082, 0.082]:
				_box(torso, Vector3(x, -0.103, -0.105), Vector3(0.145, 0.025, 0.036), cloth.lightened(0.24))
		1:
			for side: float in [-1.0, 1.0]:
				var vest := _box(torso, Vector3(side * 0.073, 0.143, -0.102), Vector3(0.12, 0.259, 0.042), cloth.darkened(0.24))
				vest.rotation.z = side * 0.16
				for y: float in [0.062, 0.127, 0.193]:
					_box(torso, Vector3(side * 0.046, y, -0.127), Vector3(0.035, 0.009, 0.009), Color("#ceab77"))
		2:
			for side: float in [-1.0, 1.0]:
				_frustum(torso, Vector3(side * 0.090, -0.105, 0.007), 0.072, 0.10, 0.24, cloth.darkened(0.13), 5)
				_box(torso, Vector3(side * 0.073, 0.169, -0.107), Vector3(0.034, 0.237, 0.022), cloth.lightened(0.39))
				for y: float in [0.086, 0.14, 0.196]:
					_ellipsoid(torso, Vector3(side * 0.048, y, -0.128), Vector3(0.027, 0.026, 0.015), COPPER)
	var cape_style := int(look["cape"])
	if cape_style < 3:
		var cape_color := team if int(look["cape_color"]) == 0 else ElfAppearance.color("cape_color", look["cape_color"])
		var length: float = [0.31, 0.54, 0.24][cape_style]
		var hem: float = [0.16, 0.21, 0.26][cape_style]
		var cape := _frustum(torso, Vector3(0, 0.258 - length * 0.5, 0.163), 0.154, hem, length, cape_color, 7)
		cape.scale = Vector3(1.0, 1.0, 0.27)
		cape.rotation.x = -0.20
		_box(torso, Vector3(0, 0.241, 0.119), Vector3(0.31, 0.045, 0.09), cape_color.lightened(0.15))
	# Riveted leather tool pouch and a loop of rolled plans stay with the builder.
	var satchel := _box(torso, Vector3(0.166, -0.044, -0.050), Vector3(0.088, 0.125, 0.117), Color("#815039"))
	satchel.rotation.z = 0.10
	_box(satchel, Vector3(0.002, 0.022, -0.061), Vector3(0.088, 0.059, 0.012), Color("#a77448"))
	_box(satchel, Vector3(0.003, 0.010, -0.070), Vector3(0.022, 0.026, 0.008), COPPER)
	var plans := _frustum(torso, Vector3(-0.174, -0.027, 0.054), 0.032, 0.032, 0.19, Color("#dbc39a"), 10)
	plans.rotation.x = 0.29
	_frustum(plans, Vector3.ZERO, 0.034, 0.034, 0.034, Color("#825335"))
	for side: int in [-1, 1]:
		var collar := _box(torso, Vector3(side * 0.047, 0.286, -0.083), Vector3(0.095, 0.046, 0.033), cloth.lightened(0.34))
		collar.rotation.z = side * 0.47
	# Keep the lobby color readable even with a custom cape.
	_ellipsoid(torso, Vector3(-0.141, 0.24, -0.131), Vector3(0.082, 0.087, 0.045), team)
	_ellipsoid(torso, Vector3(-0.141, 0.24, -0.156), Vector3(0.034, 0.038, 0.014), COPPER)


static func update_troll_equipment(rig: Node3D, damage: float, armor: float, inventory: Array[String] = []) -> void:
	var weapon_tier := clampi(floori(damage / 25.0), 0, 6)
	# Highest priority equipped weapon determines the silhouette even after rearranging the bag.
	if inventory.has("caldera_maul"):
		weapon_tier = 7
	elif inventory.has("crimson_reaper"):
		weapon_tier = 8
	elif inventory.has("thunder_grips"):
		weapon_tier = 9
	var armor_tier := clampi(floori(armor / 25.0), 0, 3)
	if int(rig.get_meta("weapon_tier", -1)) != weapon_tier:
		var elbows: Array = rig.get_meta("elbows")
		var hand: Node3D = elbows[1]
		var old_weapon := hand.get_node_or_null("TrollWeapon")
		if old_weapon != null:
			hand.remove_child(old_weapon)
			old_weapon.queue_free()
		if weapon_tier > 0:
			_make_troll_weapon(hand, weapon_tier)
		rig.set_meta("weapon_tier", weapon_tier)
	var shield_on := inventory.has("last_citadel")
	var greaves_on := inventory.has("seven_winds")
	var ornaments := int(shield_on) + 2 * int(greaves_on) + 4 * int(weapon_tier == 9)
	if int(rig.get_meta("relic_set", 0)) != ornaments:
		for piece: Node3D in rig.get_meta("relic_parts", []):
			piece.get_parent().remove_child(piece)
			piece.queue_free()
		var pieces: Array[Node3D] = []
		var offhand: Node3D = rig.get_meta("elbows")[0]
		if shield_on:
			var shield := _gear_plate(offhand, PackedVector2Array([Vector2(-0.15, -0.22), Vector2(0, -0.27),
				Vector2(0.15, -0.22), Vector2(0.132, 0.075), Vector2(0, 0.21), Vector2(-0.132, 0.075)]), 0.049, Color("#abc0d1"))
			shield.position = Vector3(-0.095, -0.054, -0.028)
			shield.rotation = Vector3(1.48, -0.93, 0.12)
			_crystal(shield, Vector3(0, 0.035, -0.04), 0.045, 0.085, Color("#6aaff1"))
			pieces.append(shield)
		if greaves_on:
			for i: int in range(2):
				var knee: Node3D = rig.get_meta("knees")[i]
				var side := -1.0 if i == 0 else 1.0
				var cuff := _frustum(knee, Vector3(0, -0.076, 0), 0.106, 0.092, 0.127, COPPER, 8)
				for j: int in range(3):
					var wing := _ellipsoid(cuff, Vector3(side * 0.096, 0.024 + j * 0.018, 0.034 + j * 0.039), Vector3(0.031, 0.125, 0.047), Color("#e6d9ac"))
					wing.rotation.x = 0.44 + j * 0.23
				pieces.append(cuff)
		if weapon_tier == 9:
			_make_troll_weapon(offhand, 9)
			pieces.append(offhand.get_node("TrollWeapon"))
		rig.set_meta("relic_parts", pieces)
		rig.set_meta("relic_set", ornaments)
	if int(rig.get_meta("armor_tier", -1)) != armor_tier:
		for piece: Node3D in rig.get_meta("armor_parts", []):
			piece.get_parent().remove_child(piece)
			piece.queue_free()
		rig.set_meta("armor_parts", _make_troll_armor(rig, armor_tier))
		rig.set_meta("armor_tier", armor_tier)


static func _make_troll_weapon(hand: Node3D, tier: int) -> void:
	var weapon := Node3D.new()
	weapon.name = "TrollWeapon"
	weapon.position = Vector3(0, -0.144, -0.03)
	hand.add_child(weapon)
	var wood := Color("#895f3e")
	var steel := Color("#a7c0c8")
	match tier:
		7:
			_frustum(weapon, Vector3(0, 0, -0.32), 0.038, 0.047, 0.90, wood, 9).rotation.x = PI * 0.5
			var block := _frustum(weapon, Vector3(0, 0, -0.72), 0.205, 0.205, 0.56, Color("#433839"), 8)
			block.rotation.z = PI * 0.5
			for x: float in [-0.245, -0.10, 0.12, 0.245]:
				var band := _frustum(block, Vector3(0, x, 0), 0.209, 0.209, 0.018, Color("#ff963e"), 8)
				_charged_tower_part(band, 1.35)
		8:
			_frustum(weapon, Vector3(0, 0, -0.012), 0.035, 0.033, 0.30, wood, 8).rotation.x = PI * 0.5
			_box(weapon, Vector3(0, 0, -0.16), Vector3(0.25, 0.054, 0.056), COPPER)
			var blade := PackedVector2Array([Vector2(-0.08, -0.16), Vector2(0.07, -0.16), Vector2(0.12, -0.52),
				Vector2(0.27, -0.92), Vector2(0.03, -0.76), Vector2(-0.07, -0.50)])
			_gear_plate(weapon, blade, 0.046, Color("#d44e69"))
			_ellipsoid(weapon, Vector3(0, 0.031, -0.175), Vector3(0.071, 0.043, 0.092), Color("#ff875a"))
		9:
			_ellipsoid(weapon, Vector3(0, 0.015, -0.032), Vector3(0.251, 0.196, 0.251), METAL)
			for i: int in range(3):
				var talon := _frustum(weapon, Vector3((i - 1) * 0.064, 0.01, -0.157), 0.003, 0.025, 0.19, Color("#94d8ff"), 5)
				talon.rotation.x = -1.02
				_charged_tower_part(talon, 1.2)
		1:
			var log_mesh := _frustum(weapon, Vector3(0, 0, -0.22), 0.098, 0.108, 0.52, wood, 9)
			log_mesh.rotation.x = -PI * 0.5
			_surface(log_mesh, 1)
			for z: float in [-0.478, 0.039]:
				_frustum(weapon, Vector3(0, 0, z), 0.085, 0.090, 0.014, Color("#cf9b63"), 9).rotation.x = PI * 0.5
				_frustum(weapon, Vector3(0, 0, z - 0.010), 0.035, 0.035, 0.007, Color("#a87950"), 9).rotation.x = PI * 0.5
			_frustum(weapon, Vector3(0.105, 0.030, -0.35), 0.017, 0.043, 0.12, wood.darkened(0.12)).rotation.z = -1.02
		2:
			_frustum(weapon, Vector3(0, 0, -0.15), 0.052, 0.036, 0.44, wood, 8).rotation.x = -PI * 0.5
			_frustum(weapon, Vector3(0, 0, -0.42), 0.128, 0.054, 0.36, wood.darkened(0.20), 8).rotation.x = -PI * 0.5
			for z: float in [-0.49, -0.565]:
				_frustum(weapon, Vector3(0, 0, z), 0.112, 0.116, 0.034, METAL, 8).rotation.x = -PI * 0.5
				for side: float in [-1.0, 1.0]:
					_ellipsoid(weapon, Vector3(side * 0.106, 0, z), Vector3(0.051, 0.044, 0.043), COPPER)
		4:
			_frustum(weapon, Vector3(0, 0, 0.015), 0.030, 0.030, 0.24, TIMBER, 8).rotation.x = -PI * 0.5
			_box(weapon, Vector3(0, 0, -0.115), Vector3(0.285, 0.054, 0.062), COPPER)
			_ellipsoid(weapon, Vector3(0, 0, 0.146), Vector3(0.078, 0.071, 0.067), METAL)
			_gear_plate(weapon, PackedVector2Array([Vector2(-0.088, -0.143), Vector2(0.088, -0.143),
				Vector2(0.089, -0.63), Vector2(0, -0.823), Vector2(-0.089, -0.63)]), 0.046, steel)
			_box(weapon, Vector3(0, 0.024, -0.405), Vector3(0.017, 0.014, 0.495), METAL.lightened(0.19))
		_:
			var massive := tier >= 5
			var head_z := -0.70 if massive else -0.48
			_frustum(weapon, Vector3(0, 0, head_z * 0.48), 0.038 if massive else 0.029, 0.032,
				absf(head_z) + 0.28, wood, 9).rotation.x = -PI * 0.5
			_box(weapon, Vector3(0, 0, head_z), Vector3(0.143, 0.137, 0.15), METAL)
			var sides := [1.0, -1.0] if massive else [1.0]
			for side: float in sides:
				var spread := 0.34 if massive else 0.234
				var outline := PackedVector2Array([
					Vector2(0.028 * side, head_z - 0.09), Vector2(spread * 0.73 * side, head_z - 0.17),
					Vector2(spread * side, head_z - 0.10), Vector2(spread * side, head_z + 0.13),
					Vector2(spread * 0.73 * side, head_z + 0.20), Vector2(0.035 * side, head_z + 0.065)])
				_gear_plate(weapon, outline, 0.075 if massive else 0.062, Color("#68889c") if tier == 6 else steel)
				var edge := _box(weapon, Vector3(spread * side, 0, head_z + 0.014), Vector3(0.029, 0.079, 0.23),
					Color("#5ef8ed") if tier == 6 else steel.lightened(0.23))
				if tier == 6:
					var light := edge.material_override as StandardMaterial3D
					light.emission_enabled = true
					light.emission = Color("#21dec5")
					light.emission_energy_multiplier = 1.7
					for i: int in range(3):
						var rune := _box(weapon, Vector3(spread * 0.61 * side, 0.044, head_z + (i - 1) * 0.067),
							Vector3(0.075, 0.014, 0.023), Color("#86fff2"))
						rune.rotation.y = side * (0.50 if i % 2 == 0 else -0.50)
						rune.material_override = light
			if tier == 6:
				var glow := OmniLight3D.new()
				glow.position.z = head_z
				glow.light_color = Color("#38dfd0")
				glow.light_energy = 0.42
				glow.omni_range = 0.78
				weapon.add_child(glow)


static func _gear_plate(parent: Node3D, outline: PackedVector2Array, thickness: float, tint: Color) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := Geometry2D.triangulate_polygon(outline)
	var face_height := thickness * 0.5
	for index: int in triangles:
		var point := outline[index]
		mesh.add_vertex(Vector3(point.x, face_height, point.y))
	for index: int in range(triangles.size() - 1, -1, -1):
		var point := outline[triangles[index]]
		mesh.add_vertex(Vector3(point.x, -face_height, point.y))
	for index: int in range(outline.size()):
		var first := outline[index]
		var second := outline[(index + 1) % outline.size()]
		var a := Vector3(first.x, face_height, first.y)
		var b := Vector3(second.x, face_height, second.y)
		var thickness_vector := Vector3.UP * thickness
		for point: Vector3 in [a, b, b - thickness_vector, a, b - thickness_vector, a - thickness_vector]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	var part := _part(parent, mesh.commit(), Vector3.ZERO, tint)
	var metal := part.material_override as StandardMaterial3D
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	metal.metallic = 0.46
	metal.roughness = 0.39
	return part


static func _make_troll_armor(rig: Node3D, tier: int) -> Array[Node3D]:
	var parts: Array[Node3D] = []
	if tier == 0:
		return parts
	var torso: Node3D = rig.get_meta("torso")
	var body_armor := Node3D.new()
	body_armor.name = "TrollArmor"
	torso.add_child(body_armor)
	parts.append(body_armor)
	if tier == 1:
		_ellipsoid(body_armor, Vector3(0, 0.151, 0.008), Vector3(0.64, 0.36, 0.425), Color("#94704f"))
		for i: int in range(5):
			var seam := _box(body_armor, Vector3((i - 2) * 0.088, 0.154, -0.193),
				Vector3(0.017, 0.282, 0.018), Color("#cfa575"))
			seam.rotation.z = -0.20
		for y: float in [0.078, 0.153, 0.228]:
			_box(body_armor, Vector3(0, y, -0.202), Vector3(0.49, 0.012, 0.016), TIMBER.lightened(0.20))
	elif tier == 2:
		_ellipsoid(body_armor, Vector3(0, 0.151, 0.010), Vector3(0.64, 0.368, 0.43), Color("#58626b"))
		var link := TorusMesh.new()
		link.inner_radius = 0.014
		link.outer_radius = 0.024
		link.rings = 8
		link.ring_segments = 5
		for row: int in range(6):
			for column: int in range(9):
				var x := (column - 4.0) * 0.053 + float(row % 2) * 0.012
				var y := 0.027 + row * 0.045
				var z := -0.21 + x * x * 0.64 + pow(y - 0.15, 2.0) * 0.72
				_part(body_armor, link, Vector3(x, y, z), Color("#b1c0c5")).rotation.x = PI * 0.5
		_box(body_armor, Vector3(0, 0.289, -0.173), Vector3(0.43, 0.045, 0.079), METAL)
	else:
		_ellipsoid(body_armor, Vector3(0, 0.17, 0.007), Vector3(0.76, 0.44, 0.51), Color("#364c58"))
		for row: int in range(3):
			var width := 0.65 - row * 0.060
			_box(body_armor, Vector3(0, 0.257 - row * 0.089, -0.216), Vector3(width, 0.115, 0.088),
				Color("#81959e").darkened(row * 0.13))
		_box(body_armor, Vector3(0, 0.193, -0.278), Vector3(0.073, 0.246, 0.043), COPPER)
		for side: float in [-1.0, 1.0]:
			_ellipsoid(body_armor, Vector3(side * 0.208, 0.244, -0.27), Vector3(0.057, 0.059, 0.031), COPPER)
		var arms: Array = rig.get_meta("arms")
		for arm: Node3D in arms:
			var pauldron := Node3D.new()
			arm.add_child(pauldron)
			parts.append(pauldron)
			_ellipsoid(pauldron, Vector3(0, 0.072, 0), Vector3(0.45, 0.20, 0.35), Color("#849ca7"))
			_box(pauldron, Vector3(0, 0.027, -0.104), Vector3(0.39, 0.063, 0.16), COPPER.darkened(0.21))
			_frustum(pauldron, Vector3(0.008, 0.215, 0.015), 0.01, 0.056, 0.17, Color("#bbcbd0"), 5)
		var elbows: Array = rig.get_meta("elbows")
		for elbow: Node3D in elbows:
			parts.append(_frustum(elbow, Vector3(0, -0.07, 0), 0.085, 0.094, 0.115, Color("#697f8a"), 6))
		var knees: Array = rig.get_meta("knees")
		for shin: Node3D in knees:
			parts.append(_box(shin, Vector3(0, -0.077, -0.067), Vector3(0.145, 0.165, 0.055), Color("#8da2aa")))
	return parts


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
	torso.position.y = float(rig.get_meta("torso_height")) + absf(stride) * 0.044 + sin(tick * 0.13) * 0.011 * (1.0 - blend)
	torso.rotation = Vector3(-blend * 0.16, stride * 0.12, stride * 0.06)
	if not moving and not work_direction.is_zero_approx():
		var swing := smoothstep(-0.8, 0.85, sin(tick * 0.54))
		arms[1].rotation.x = lerpf(-0.33, -2.14, swing)
		elbows[1].rotation.x = lerpf(-0.13, -0.85, swing)
		torso.rotation.x = lerpf(0.23, -0.16, swing)


static func arm_champion(rig: Node3D, heavy: bool) -> void:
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


static func make_rally_flag(parent: Node3D) -> Node3D:
	var flag := Node3D.new()
	flag.name = "RallyFlag"
	parent.add_child(flag)
	var base := TorusMesh.new()
	base.inner_radius = 0.30
	base.outer_radius = 0.36
	_part(flag, base, Vector3.UP * 0.06, COPPER)
	_frustum(flag, Vector3.UP * 0.73, 0.026, 0.036, 1.46, TIMBER, 8)
	_ellipsoid(flag, Vector3.UP * 1.49, Vector3.ONE * 0.13, COPPER)
	_box(flag, Vector3(0.23, 1.38, 0), Vector3(0.52, 0.046, 0.05), COPPER)
	var pennant := _box(flag, Vector3(0.245, 1.18, 0), Vector3(0.43, 0.34, 0.038), Color("#e0a045"))
	pennant.rotation.z = -0.07
	_box(flag, Vector3(0.245, 1.14, 0), Vector3(0.09, 0.085, 0.051), Color("#523631")).rotation.z = PI * 0.25
	flag.hide()
	return flag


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
		_ellipsoid(rig, Vector3(side * 0.095, 0.625, -0.795), Vector3(0.075, 0.072, 0.147), fur.lightened(0.28))
		_frustum(rig, Vector3(side * 0.081, 0.547, -0.816), 0.018, 0.002, 0.072, Color("#d6cfba"), 5)
		for i: int in range(3):
			var tuft := _frustum(rig, Vector3(side * (0.177 + 0.021 * i), 0.627 - i * 0.05, -0.414 + i * 0.103), 0.101, 0.005, 0.189, fur.lightened(0.20 - i * 0.059), 5)
			tuft.rotation.x = -0.48
			tuft.rotation.z = side * 0.25
	_ellipsoid(rig, Vector3(0, 0.638, -0.930), Vector3(0.155, 0.091, 0.082), Color("#2c2b2c"))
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
		"camp":
			_make_town_hall(parent, size, color, level)
		"research":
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
			var turret := _frustum(parent, Vector3(width * 0.25, height * 0.88, -depth * 0.27), 0.21, 0.34, height * 0.51, STONE, 6)
			_surface(turret, 0)
			_surface(_frustum(parent, Vector3(width * 0.25, height * 1.20, -depth * 0.27), 0.015, 0.28, 0.52, color, 7), 2)
			_crystal(parent, Vector3(width * 0.25, height * 1.22, -depth * 0.27), 0.12, 0.23, Color("#afc0eb"))
			for index: int in range(1, level):
				var tower_point := Vector3(-width * 0.33, height * (0.63 + index * 0.097), depth * (0.20 - index * 0.25))
				_frustum(parent, tower_point, 0.14, 0.24, height * 0.45, METAL, 6)
				_crystal(parent, tower_point + Vector3.UP * height * 0.22, 0.11, 0.28 + index * 0.10, color.lightened(0.37))
		"tower", "cannon", "frost", "fire", "arcane", "poison", "watch":
			_make_tower(parent, kind, size, color, level)
		"wall":
			_box(parent, Vector3(0, 0.19, 0), Vector3(width, 0.38, depth), STONE.darkened(0.25))
			_surface(_box(parent, Vector3(0, height * 0.50, 0), Vector3(width * 0.97, height * 0.56, depth * 0.97), STONE.lerp(color, 0.57)), 0)
			for x: float in [-0.32, 0.0, 0.32]:
				_box(parent, Vector3(x * width, height * 0.86, 0), Vector3(width * 0.29, height * 0.27, depth * 0.93), TRIM.lerp(color, 0.42))
			if level >= 3:
				for side: float in [-1, 1]:
					_surface(_box(parent, Vector3(side * width * 0.35, height * 0.35, 0), Vector3(width * 0.16, height * 0.76, depth * 1.01), STONE.lightened(0.10)), 0)
			if level >= 5:
				_box(parent, Vector3(0, height * 0.56, 0), Vector3(width * 0.95, 0.075, depth * 1.025), METAL.lerp(color, 0.25))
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
			if kind == "elf_shop":
				for index: int in range(3):
					var x := (index - 1) * width * 0.33
					_crystal(parent, Vector3(x, 0.74, depth * 0.48), 0.049, 0.11 + 0.057 * index, Color("#94bde6"))
				if level >= 2:
					for side: float in [-1, 1]:
						_box(parent, Vector3(side * width * 0.38, 0.38, -depth * 0.25), Vector3(0.18, 0.53, 0.24), STONE)
				if level >= 4:
					_prism(parent, Vector3(0, 1.53, -0.07), Vector3(width * 0.97, 0.46, depth * 0.63), color.darkened(0.29), 2)
					_crystal(parent, Vector3(0, 1.48, depth * 0.48), 0.10, 0.28, Color("#aacfef"))
		"repair", "barracks":
			_make_barracks(parent, size, level, kind == "repair")
			if kind == "barracks":
				_box(parent, Vector3(0, height * 0.93, depth * 0.48), Vector3(width * 0.29, 0.69, 0.08), Color("#586f9a"))
		"hunter_camp":
			_make_fortress(parent, size, level)
		"mine":
			_make_mine(parent, size, level)
		"mill":
			_make_sawmill(parent, size)
		"crystal":
			_make_crystal_quarry(parent, size, level)


static func crystal_height(level: int) -> float:
	return [1.32, 1.50, 1.73, 1.99, 2.26, 2.59][clampi(level - 1, 0, 5)]


static func _crystal(parent: Node3D, origin: Vector3, radius: float, length: float, tint: Color, tilt := 0.0) -> Node3D:
	var shard := Node3D.new()
	shard.position = origin
	shard.rotation.z = tilt
	parent.add_child(shard)
	_frustum(shard, Vector3.UP * length * 0.32, radius, radius * 0.83, length * 0.64, tint, 6)
	var tip := _frustum(shard, Vector3.UP * length * 0.82, 0.006, radius, length * 0.36, tint.lightened(0.14), 6)
	var crystal_material := tip.material_override as StandardMaterial3D
	crystal_material.emission_enabled = true
	crystal_material.emission = tint
	crystal_material.emission_energy_multiplier = 0.22
	return shard


static func _beam(parent: Node3D, from: Vector3, to: Vector3, width: float, tint: Color) -> MeshInstance3D:
	var direction := to - from
	var beam := _box(parent, (from + to) * 0.5, Vector3(width, width, direction.length()), tint)
	var up := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	beam.basis = Basis.looking_at(direction, up)
	return beam


static func _make_crystal_quarry(parent: Node3D, size: Vector3, level: int) -> void:
	var width := size.x
	var depth := size.z
	var height := crystal_height(level)
	var slate := STONE.darkened(0.20)
	var ore := Color("#67badd").lerp(Color("#b497ee"), (level - 1) * 0.17)
	_surface(_frustum(parent, Vector3(0, 0.125, 0), width * 0.46, width * 0.52, 0.25, slate, 8), 0)
	_frustum(parent, Vector3(0, 0.25, 0), width * 0.35, width * 0.34, 0.09, Color("#243641"), 8)
	for index: int in range(7):
		var angle := index * TAU / 8.0
		var point := Vector3(sin(angle) * width * 0.405, 0.23, cos(angle) * depth * 0.405)
		var rock := _frustum(parent, point, 0.11, 0.21, 0.25 + 0.09 * (index % 3), slate.lightened((index % 3) * 0.12), 5)
		rock.rotation.y = angle
	for index: int in range(3 + level):
		var angle := index * 2.39996
		var radius := 0.12 + (index % 4) * 0.13
		var point := Vector3(cos(angle) * radius, 0.28, sin(angle) * radius)
		var shard := _crystal(parent, point, 0.105 + 0.024 * (index % 3), height * 0.37 + 0.12 * (index % 4), ore.lightened((index % 3) * 0.08), cos(angle) * 0.28)
		shard.rotation.y = angle
	if level == 1:
		_beam(parent, Vector3(-width * 0.43, 0.29, 0.43), Vector3(-width * 0.27, 0.69, 0.26), 0.053, TIMBER)
		_box(parent, Vector3(-width * 0.27, 0.68, 0.26), Vector3(0.25, 0.06, 0.075), TRIM)
		_box(parent, Vector3(width * 0.29, 0.24, depth * 0.39), Vector3(0.33, 0.25, 0.27), TIMBER)
		return
	for side: float in [-1, 1]:
		var x := side * width * 0.37
		_beam(parent, Vector3(x, 0.18, depth * 0.32), Vector3(x, 0.22, 0.03), 0.053, TRIM)
		var frame := TIMBER if level == 2 else METAL
		_surface(_box(parent, Vector3(x, height * 0.36, -depth * 0.24), Vector3(0.15, height * 0.64, 0.17), frame), 1 if level == 2 else 3)
		_beam(parent, Vector3(x, 0.31, depth * 0.27), Vector3(x, height * 0.70, -depth * 0.24), 0.085, frame)
	_box(parent, Vector3(0, height * 0.72, -depth * 0.24), Vector3(width * 0.86, 0.14, 0.18), TIMBER if level == 2 else TRIM)
	if level == 2:
		_frustum(parent, Vector3(0, height * 0.72, -depth * 0.14), 0.19, 0.19, 0.08, TIMBER, 12).rotation.x = PI * 0.5
		_beam(parent, Vector3(0, height * 0.72, -depth * 0.10), Vector3(0, 0.47, 0), 0.025, COPPER.darkened(0.35))
		return
	var arm_end := Vector3(width * 0.23, height * 0.87, depth * 0.19)
	_beam(parent, Vector3(-width * 0.28, height * 0.72, -depth * 0.27), arm_end, 0.12, METAL)
	_frustum(parent, arm_end - Vector3.UP * 0.22, 0.14, 0.039, 0.42, COPPER, 6)
	for rung: int in range(5):
		_box(parent, Vector3(-width * 0.39, 0.26 + rung * 0.19, depth * 0.11), Vector3(0.14, 0.04, 0.28), TRIM)
	if level >= 4:
		for side: float in [-1, 1]:
			var x := side * width * 0.36
			_frustum(parent, Vector3(x, 0.50, depth * 0.28), 0.18, 0.21, 0.72, slate, 8)
			for ring: int in range(level - 1):
				_frustum(parent, Vector3(x, 0.34 + ring * 0.12, depth * 0.28), 0.22, 0.22, 0.051, ore.lerp(COPPER, 0.36), 8)
	if level >= 5:
		for side: float in [-1, 1]:
			var x := side * width * 0.36
			_beam(parent, Vector3(x, height * 0.73, -depth * 0.24), Vector3(x, height * 0.95, depth * 0.01), 0.15, TRIM)
			_crystal(parent, Vector3(x, height * 0.75, depth * 0.26), 0.13, 0.37, ore, side * 0.19)
		_box(parent, Vector3(0, height * 0.94, depth * 0.01), Vector3(width * 0.80, 0.10, 0.25), slate)
	if level == 6:
		_crystal(parent, Vector3(0, height * 0.78, 0), 0.25, 0.64, ore)
		for side: float in [-1, 1]:
			_beam(parent, Vector3(side * width * 0.33, height * 0.93, 0), Vector3(side * width * 0.26, height * 0.75, depth * 0.31), 0.082, ore)
			_box(parent, Vector3(side * width * 0.42, 0.29, 0), Vector3(0.20, 0.34, depth * 0.55), METAL)


static func _make_sawmill(parent: Node3D, size: Vector3) -> void:
	var workshop := Node3D.new()
	workshop.scale = Vector3(size.x * 0.5, 1, size.z * 0.5)
	parent.add_child(workshop)
	var wood := Color("#856143")
	var cut_wood := Color("#e0ad6b")
	var steel := Color("#8999a1")
	_surface(_box(workshop, Vector3(0, 0.07, 0), Vector3(1.97, 0.14, 1.98), STONE.darkened(0.18)), 0)
	_surface(_box(workshop, Vector3(0, 0.52, -0.91), Vector3(1.72, 0.86, 0.13), wood), 1)
	for side: float in [-1.0, 1.0]:
		_surface(_box(workshop, Vector3(side * 0.82, 0.53, -0.53), Vector3(0.16, 0.84, 0.78), wood), 1)
		_surface(_box(workshop, Vector3(side * 0.80, 0.54, -0.20), Vector3(0.15, 0.90, 0.15), TIMBER), 1)
	_prism(workshop, Vector3(0, 1.15, -0.54), Vector3(1.92, 0.61, 0.90), Color("#5d735e"), 2)
	# The front wall leaves an opening directly over the feed table.
	_surface(_box(workshop, Vector3(-0.49, 0.53, -0.20), Vector3(0.70, 0.86, 0.13), wood), 1)
	_surface(_box(workshop, Vector3(0.63, 0.53, -0.20), Vector3(0.38, 0.86, 0.13), wood), 1)
	_box(workshop, Vector3(0.16, 0.69, -0.20), Vector3(0.64, 0.18, 0.13), TIMBER)
	_box(workshop, Vector3(0.16, 0.42, -0.29), Vector3(0.53, 0.37, 0.05), Color("#251d17"))
	var table_x := 0.18
	var table_top := 0.39
	for side: float in [-1.0, 1.0]:
		var x := table_x + side * 0.19
		_surface(_box(workshop, Vector3(x, 0.28, 0.32), Vector3(0.115, 0.23, 1.23), TIMBER), 1)
		_box(workshop, Vector3(x, table_top, 0.32), Vector3(0.045, 0.035, 1.22), METAL)
	for row: int in range(5):
		_frustum(workshop, Vector3(table_x, table_top - 0.013, -0.10 + row * 0.22),
			0.036, 0.036, 0.34, steel.darkened(0.27), 10).rotation.z = PI * 0.5
	var saw := Node3D.new()
	saw.name = "CircularSaw"
	saw.position = Vector3(table_x, table_top + 0.018, 0.24)
	workshop.add_child(saw)
	_frustum(saw, Vector3.ZERO, 0.228, 0.228, 0.036, steel, 24).rotation.z = PI * 0.5
	for index: int in range(18):
		var angle := index * TAU / 18.0
		var point := Vector3(0, cos(angle), sin(angle)) * 0.235
		var tooth := _box(saw, point, Vector3(0.039, 0.074, 0.038), Color("#c1ccd1"))
		tooth.rotation.x = angle - 0.28
	_frustum(saw, Vector3.ZERO, 0.064, 0.064, 0.12, Color("#455055"), 8).rotation.z = PI * 0.5
	_box(workshop, Vector3(table_x + 0.29, 0.40, 0.24), Vector3(0.11, 0.23, 0.13), METAL)

	var feed := Node3D.new()
	feed.name = "TimberFeed"
	workshop.add_child(feed)
	var whole := _box(feed, Vector3.ZERO, Vector3(0.30, 0.16, 0.47), cut_wood)
	whole.name = "WholeBeam"
	_surface(whole, 1)
	var halves: Array[MeshInstance3D] = []
	for side: int in [-1, 1]:
		var half := _box(feed, Vector3(side * 0.075, 0, 0), Vector3(0.147, 0.16, 0.47), cut_wood.lightened(0.08))
		half.name = "LeftHalf" if side < 0 else "RightHalf"
		_surface(half, 1)
		halves.append(half)
	for row: int in range(3):
		_surface(_box(workshop, Vector3(-0.46, 0.19 + row * 0.105, 0.56),
			Vector3(0.54 - row * 0.067, 0.097, 0.49 - row * 0.02), cut_wood.darkened(row * 0.08)), 1)
	_box(workshop, Vector3(table_x, 0.15, 0.88), Vector3(0.55, 0.06, 0.20), TIMBER)
	parent.set_meta("sawmill", {"saw": saw, "feed": feed, "whole": whole, "halves": halves})
	animate_sawmill(parent, 0.0)


static func animate_sawmill(parent: Node3D, seconds: float) -> void:
	var motion: Dictionary = parent.get_meta("sawmill")
	var saw: Node3D = motion["saw"]
	var feed: Node3D = motion["feed"]
	var whole: MeshInstance3D = motion["whole"]
	var halves: Array[MeshInstance3D] = motion["halves"]
	var cycle := fposmod(seconds, 3.4) / 3.4
	saw.rotation.x = fposmod(seconds * 19.0, TAU)
	var travel := minf(1.0, cycle / 0.9)
	var z := lerpf(-0.41, 0.72, travel)
	var dropping := smoothstep(0.80, 0.94, cycle)
	feed.position = Vector3(0.18, 0.485 - dropping * 0.29, z)
	feed.rotation.x = dropping * 0.45
	feed.visible = cycle < 0.94
	whole.visible = z < 0.15
	var separation := smoothstep(0.15, 0.69, z) * 0.066
	for index: int in range(halves.size()):
		var side := -1.0 if index == 0 else 1.0
		halves[index].visible = not whole.visible
		halves[index].position.x = side * (0.075 + separation)
		halves[index].rotation.y = side * separation * 1.8


static func mine_height(level: int) -> float:
	return [0.57, 1.56, 1.90, 2.12, 2.50, 2.91][clampi(level - 1, 0, 5)]


static func _make_mine(parent: Node3D, size: Vector3, level: int) -> void:
	var yard := Node3D.new()
	yard.scale = Vector3(size.x * 0.5, 1, size.z * 0.5)
	parent.add_child(yard)
	var rock := Color("#696359")
	var ore := Color("#a08046")
	var steel := Color("#52616a")
	_surface(_box(yard, Vector3(0, 0.045, 0), Vector3(1.96, 0.09, 1.96), Color("#524738")), 0)
	var shaft := Node3D.new()
	shaft.name = "OpenShaft"
	yard.add_child(shaft)
	_box(shaft, Vector3(0, 0.098, -0.24), Vector3(1.13, 0.03, 1.08), Color("#131210"))
	for side: float in [-1.0, 1.0]:
		for row: int in range(3):
			var z := -0.69 + row * 0.43
			var stone := _box(shaft, Vector3(side * (0.64 + row * 0.025), 0.215, z),
				Vector3(0.46, 0.37 - row * 0.065, 0.48), rock.lightened((row + 1) * 0.05))
			stone.rotation = Vector3(0.11 * side, 0.21 * side, -0.23 * side)
			_surface(stone, 0)
	_surface(_box(shaft, Vector3(0, 0.30, -0.79), Vector3(1.28, 0.49, 0.29), rock.darkened(0.04)), 0)
	_box(shaft, Vector3(0, 0.23, -0.61), Vector3(0.75, 0.26, 0.036), Color("#1c1916"))
	var track := Node3D.new()
	track.name = "InclineRails"
	track.position = Vector3(0, 0.158, 0.31)
	track.rotation.x = -0.13
	shaft.add_child(track)
	for row: int in range(6):
		_surface(_box(track, Vector3(0, 0, -0.50 + row * 0.22), Vector3(0.54, 0.054, 0.091), TIMBER), 1)
	for side: float in [-1.0, 1.0]:
		_box(track, Vector3(side * 0.15, 0.043, 0.03), Vector3(0.040, 0.065, 1.28), steel.lightened(0.22))
	_box(shaft, Vector3(-0.66, 0.24, 0.64), Vector3(0.25, 0.27, 0.28), TIMBER)
	if level == 1:
		return

	var machinery := Node3D.new()
	machinery.name = "Hoist"
	yard.add_child(machinery)
	var industrial := level >= 4
	var beams := steel if industrial else TIMBER
	var head := 1.27 if level < 3 else 1.64 + maxf(0.0, (level - 4.0) * 0.31)
	var hoist_x := 0.65
	_surface(_box(machinery, Vector3(hoist_x, head * 0.51, -0.32),
		Vector3(0.16, head, 0.18), beams), 1 if not industrial else 0)
	_surface(_box(machinery, Vector3(0.30, head, -0.32),
		Vector3(0.94, 0.13, 0.18), beams), 1 if not industrial else 0)
	var brace := _box(machinery, Vector3(0.43, head - 0.27, -0.32), Vector3(0.12, 0.57, 0.12), beams)
	brace.rotation.z = -0.52
	var cable_x := -0.11
	_box(machinery, Vector3(cable_x, (head + 0.54) * 0.5, -0.32), Vector3(0.026, head - 0.54, 0.027), METAL)
	_frustum(machinery, Vector3(cable_x, 0.46, -0.32), 0.13, 0.102, 0.19, METAL, 8)
	_ellipsoid(machinery, Vector3(cable_x, 0.55, -0.32), Vector3(0.18, 0.10, 0.17), ore)
	_frustum(machinery, Vector3(hoist_x, head - 0.07, -0.17), 0.17, 0.17, 0.08, ore, 12).rotation.x = PI * 0.5
	if level == 2:
		return

	_surface(_box(machinery, Vector3(-0.66, head * 0.51, -0.51), Vector3(0.14, head, 0.15), beams), 1 if not industrial else 0)
	_box(machinery, Vector3(0, head + 0.09, -0.51), Vector3(1.49, 0.11, 0.20), beams)
	var cart := Node3D.new()
	cart.name = "OreCart"
	cart.position = Vector3(0, 0.24, 0.62)
	yard.add_child(cart)
	_box(cart, Vector3(0, 0.20, 0), Vector3(0.36, 0.19, 0.33), steel.darkened(0.22))
	_ellipsoid(cart, Vector3(0, 0.30, 0), Vector3(0.28, 0.15, 0.27), ore)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.111, 0.111]:
			_frustum(cart, Vector3(side * 0.16, 0.074, z), 0.065, 0.065, 0.045, METAL, 10).rotation.z = PI * 0.5
	if level == 3:
		return

	var engine := Node3D.new()
	engine.name = "MachineHouse"
	yard.add_child(engine)
	_surface(_box(engine, Vector3(0.66, 0.51, 0.27), Vector3(0.63, 0.80, 0.78), Color("#7d7160")), 0)
	_prism(engine, Vector3(0.65, 1.01, 0.26), Vector3(0.71, 0.27, 0.83), steel, 2)
	var stack_height := 1.98 if level < 6 else 2.77
	_frustum(engine, Vector3(0.76, (stack_height + 0.91) * 0.5, 0.00), 0.08, 0.13, stack_height - 0.91, METAL, 10)
	_frustum(engine, Vector3(0.76, stack_height, 0.00), 0.13, 0.14, 0.12, steel, 10)
	_box(engine, Vector3(0.65, 0.59, 0.676), Vector3(0.26, 0.18, 0.04), Color("#c0925c"))
	if level >= 5:
		for x: float in [-0.69, 0.70]:
			_box(machinery, Vector3(x, head * 0.5, -0.82), Vector3(0.17, head, 0.17), steel)
		_box(machinery, Vector3(0, head + 0.09, -0.67), Vector3(1.62, 0.13, 0.64), steel.lightened(0.10))
		for side: float in [-1.0, 1.0]:
			var support := _box(machinery, Vector3(0, head * 0.59, -0.79), Vector3(0.079, 1.56, 0.08), METAL)
			support.rotation.z = side * 0.59
		_frustum(machinery, Vector3(0, head + 0.32, -0.52), 0.215, 0.215, 0.15, steel, 14).rotation.x = PI * 0.5
	if level == 6:
		var chute := _box(engine, Vector3(-0.63, 0.61, 0.27), Vector3(0.39, 0.12, 1.02), steel.lightened(0.13))
		chute.rotation.x = -0.33
		for side: float in [-1.0, 1.0]:
			_box(engine, Vector3(-0.63 + side * 0.18, 0.69, 0.27), Vector3(0.055, 0.12, 1.02), METAL).rotation.x = -0.33
		_surface(_box(engine, Vector3(-0.63, 0.30, 0.72), Vector3(0.51, 0.32, 0.48), rock), 0)
		_ellipsoid(engine, Vector3(-0.63, 0.46, 0.68), Vector3(0.39, 0.13, 0.35), ore)


static func town_hall_height(level: int) -> float:
	return [1.32, 1.80, 2.45, 2.95][clampi(level - 1, 0, 3)]


static func _make_town_hall(parent: Node3D, size: Vector3, team: Color, level: int) -> void:
	var width := size.x
	var depth := size.z
	var front := depth * 0.43
	var height := town_hall_height(level)
	var stone := Color("#84857a")
	var cloth := Color("#c6ae85")
	if level == 1:
		_surface(_box(parent, Vector3(0, 0.045, 0), Vector3(width, 0.09, depth), Color("#655646")), 1)
		_prism(parent, Vector3(0, height * 0.5 + 0.08, 0), Vector3(width * 0.88, height - 0.16, depth * 0.89), cloth, 3)
		_prism(parent, Vector3(0, 0.43, front + 0.032), Vector3(width * 0.39, 0.72, 0.06), Color("#35302b"), 3)
		_box(parent, Vector3(0, height - 0.10, 0), Vector3(0.055, 0.052, depth * 0.94), team)
		for side: float in [-1.0, 1.0]:
			var seam := _box(parent, Vector3(side * width * 0.22, 0.66, front + 0.022), Vector3(0.044, 1.38, 0.038), team.darkened(0.12))
			seam.rotation.z = side * 0.61
			_box(parent, Vector3(side * width * 0.45, 0.10, front), Vector3(0.055, 0.20, 0.055), TIMBER)
		return

	_surface(_box(parent, Vector3(0, 0.105, 0), Vector3(width, 0.21, depth), stone.darkened(0.15)), 0)
	if level == 4:
		_surface(_box(parent, Vector3(0, 1.18, 0), Vector3(width * 0.82, 2.03, depth * 0.79), stone), 0)
		_surface(_box(parent, Vector3(0, 2.18, 0), Vector3(width * 0.90, 0.12, depth * 0.89), stone.lightened(0.17)), 0)
		for side: float in [-1.0, 1.0]:
			var turret := Vector3(side * width * 0.35, 0, depth * 0.31)
			_surface(_box(parent, turret + Vector3.UP * 1.37, Vector3(0.52, 2.50, 0.59), stone.darkened(0.12)), 0)
			_box(parent, turret + Vector3.UP * 2.61, Vector3(0.59, 0.13, 0.64), TRIM)
			for offset: float in [-0.20, 0.20]:
				for end: float in [-0.21, 0.21]:
					_box(parent, turret + Vector3(offset, 2.79, end), Vector3(0.16, 0.23, 0.18), stone.lightened(0.18))
			_box(parent, turret + Vector3(0, 1.97, 0.304), Vector3(0.08, 0.34, 0.025), Color("#242624"))
			_box(parent, Vector3(side * 0.49, 1.72, front + 0.035), Vector3(0.23, 0.65, 0.04), team.darkened(0.16))
		for z: float in [-depth * 0.40, depth * 0.40]:
			for i: int in range(-2, 3):
				_box(parent, Vector3(i * width * 0.15, 2.33, z), Vector3(width * 0.09, 0.22, 0.16), stone.lightened(0.08))
		_surface(_box(parent, Vector3(0, 0.73, front + 0.014), Vector3(0.62, 1.22, 0.11), TIMBER.darkened(0.27)), 1)
		_box(parent, Vector3(0, 1.37, front + 0.02), Vector3(0.82, 0.15, 0.18), TRIM)
		for offset: int in range(-2, 3):
			_box(parent, Vector3(offset * 0.098, 0.74, front + 0.079), Vector3(0.034, 1.14, 0.046), METAL)
		return

	var large := level == 3
	var wall_top := 1.65 if large else 1.08
	var wall_color := Color("#c0ad89") if large else Color("#967355")
	_surface(_box(parent, Vector3(0, (wall_top + 0.18) * 0.5, 0), Vector3(width * 0.84, wall_top - 0.18, depth * 0.82),
		wall_color), 0 if large else 1)
	_prism(parent, Vector3(0, (height + wall_top) * 0.5, 0), Vector3(width * 1.02, height - wall_top, depth * 1.01),
		team.darkened(0.46) if large else Color("#79604a"), 2)
	_box(parent, Vector3(0, height - 0.025, 0), Vector3(0.10, 0.085, depth * 1.015), TIMBER)
	_surface(_box(parent, Vector3(0, 0.59, front), Vector3(0.50, 0.81, 0.10), TIMBER.darkened(0.20)), 1)
	_box(parent, Vector3(0, 1.03, front + 0.015), Vector3(0.57, 0.10, 0.14), TIMBER)
	for side: float in [-1.0, 1.0]:
		_box(parent, Vector3(side * width * 0.39, wall_top * 0.56, front), Vector3(0.105, wall_top * 0.88, 0.10), TIMBER)
		var window_y := 1.37 if large else 0.73
		_box(parent, Vector3(side * width * 0.27, window_y, front + 0.03), Vector3(0.30, 0.27, 0.10), TIMBER.darkened(0.21))
		_box(parent, Vector3(side * width * 0.27, window_y, front + 0.082), Vector3(0.17, 0.15, 0.027), COPPER)
		if large:
			var brace := _box(parent, Vector3(side * width * 0.24, 0.64, front + 0.025), Vector3(0.087, 0.77, 0.087), TIMBER)
			brace.rotation.z = -side * 0.47
	if large:
		_box(parent, Vector3(0, 1.16, front + 0.039), Vector3(width * 0.85, 0.115, 0.14), TIMBER)
		_surface(_box(parent, Vector3(-width * 0.30, height - 0.20, -depth * 0.24), Vector3(0.29, 0.49, 0.29), stone), 0)
	_box(parent, Vector3(0, wall_top + 0.10, front + 0.11), Vector3(0.24, 0.33, 0.045), team)


static func _prism(parent: Node3D, position: Vector3, size: Vector3, color: Color, surface_kind: int) -> void:
	var mesh := PrismMesh.new()
	mesh.size = size
	_surface(_part(parent, mesh, position, color), surface_kind)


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


static func _make_barracks(parent: Node3D, size: Vector3, level: int, engineers: bool) -> void:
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
	if engineers:
		var gantry := Color("#725a45") if level == 1 else METAL
		for side: float in [-1, 1]:
			var x := side * width * 0.37
			_box(parent, Vector3(x, height * 0.35, size.z * 0.45), Vector3(0.13 + level * 0.031, height * 0.69, 0.15), gantry)
			if level >= 2:
				_box(parent, Vector3(x, 0.22, size.z * 0.34), Vector3(0.36, 0.28, 0.26), METAL)
				_box(parent, Vector3(x, 0.31, size.z * 0.49), Vector3(0.19, 0.055, 0.039), COPPER)
		_box(parent, Vector3(0, height * 0.76, size.z * 0.45), Vector3(width * 0.87, 0.14, 0.16), gantry)
		if level >= 3:
			for side: float in [-1, 1]:
				_beam(parent, Vector3(side * 0.49, height * 0.76, size.z * 0.45), Vector3(side * 0.18, height * 1.13, size.z * 0.36), 0.10, COPPER.darkened(0.26))
			_box(parent, Vector3(0, height * 1.13, size.z * 0.37), Vector3(0.41, 0.12, 0.15), METAL)
			_frustum(parent, Vector3(0, height * 0.94, size.z * 0.48), 0.066, 0.040, 0.30, COPPER, 6)
	else:
		var shield := _frustum(parent, Vector3(-width * 0.31, height * 0.49, size.z * 0.39), 0.17, 0.13, 0.067, Color("#6d81aa"), 5)
		shield.rotation.x = PI * 0.5
		if level >= 2:
			for side: float in [-1, 1]:
				var x := side * width * 0.37
				_beam(parent, Vector3(x, 0.16, size.z * 0.43), Vector3(x * 0.79, 0.82, size.z * 0.40), 0.05, TIMBER)
				_frustum(parent, Vector3(x * 0.79, 0.85, size.z * 0.40), 0.005, 0.047, 0.13, TRIM, 5)
		if level >= 3:
			var crest := _frustum(parent, Vector3(0, height * 1.13, 0), 0.18, 0.30, 0.20, STONE, 6)
			_surface(crest, 0)
			_box(parent, Vector3(0, height * 1.29, 0), Vector3(0.06, 0.36, 0.06), METAL)
			_box(parent, Vector3(0.15, height * 1.36, 0), Vector3(0.29, 0.17, 0.03), Color("#586f9a"))


static func make_gate(body: StaticBody3D, size: Vector3, tint: Color, level: int) -> void:
	var stage := mini(4, floori(float(level - 1) / 3.0))
	var wood := TIMBER.lerp(Color("#947049"), 0.46)
	var iron := Color("#303944").lerp(tint, 0.12 if stage < 4 else 0.34)
	var stone := Color("#666765").lerp(tint, 0.09 + stage * 0.06)
	var trim := TRIM.lerp(stone, 0.35)
	var hinge_z := size.z * 0.5 - 0.13
	var leaf_span := hinge_z - 0.031
	var height := size.y * (0.73 + stage * 0.11 + posmod(level - 1, 3) * 0.015)
	var thickness := 0.15 + stage * 0.047
	var post_top := height * 1.32 + (0.10 if stage < 2 else 0.24)
	body.set_meta("gate_top", post_top)
	var leaves: Array[Node3D] = []
	var pick_shapes: Array[CollisionShape3D] = []
	for side: float in [-1.0, 1.0]:
		var post_z := side * (hinge_z + 0.18)
		var post := Node3D.new()
		post.name = "LeftPost" if side < 0.0 else "RightPost"
		post.position.z = post_z
		body.add_child(post)
		if stage < 2:
			var post_width := 0.28 + stage * 0.17
			_surface(_box(post, Vector3(0, post_top * 0.5, 0), Vector3(post_width, post_top, post_width), wood), 1)
			_box(post, Vector3(0, post_top - 0.08, 0), Vector3(post_width + 0.09, 0.12, post_width + 0.09), wood.lightened(0.23))
		else:
			_surface(_box(post, Vector3(0, -0.14, 0), Vector3(1.00, 0.54, 0.59), stone.darkened(0.26)), 0)
			_surface(_box(post, Vector3(0, height * 0.56, 0), Vector3(0.70, height * 1.45, 0.48), stone), 0)
			_box(post, Vector3(0, 0.17, 0), Vector3(0.87, 0.13, 0.56), trim)
			_box(post, Vector3(0, height * 1.27, 0), Vector3(0.85, 0.18, 0.57), trim)
			var crown := _frustum(post, Vector3(0, height * 1.32 + 0.10, 0), 0.24, 0.39, 0.19, stone.lightened(0.16), 4)
			crown.rotation.y = PI * 0.25
			_surface(crown, 0)
		if stage == 1:
			_beam(post, Vector3(-0.02, post_top * 0.77, 0), Vector3(-0.51, 0.12, side * 0.21), 0.13, wood.darkened(0.14))
		if stage >= 2:
			_surface(_box(post, Vector3(-0.38, height * 0.55, side * 0.13), Vector3(0.22, height * 1.10, 0.22), stone.lightened(0.09)), 0)
		if stage == 3:
			for corner_x: float in [-0.25, 0.25]:
				for corner_z: float in [-0.15, 0.15]:
					_box(post, Vector3(corner_x, post_top - 0.15, corner_z), Vector3(0.20, 0.29, 0.18), iron)
		if stage == 4:
			_crystal(post, Vector3.UP * (post_top - 0.18), 0.13, 0.39, tint.lightened(0.37))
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
	var design := posmod(level - 1, 3)
	if stage == 0:
		for i: int in range(BOARD_COUNT):
			var z := -side * (i + 0.5) * board_width
			var top := height * (0.87 + (0.08 + 0.043 * design) * sin(float(i + 1) / BOARD_COUNT * PI))
			_surface(_box(hinge, Vector3(0, (top + board_base) * 0.5, z),
				Vector3(thickness, top - board_base, board_width * 0.55), wood.lightened(float(i % 3) * 0.07)), 1)
		for rail: float in [0.30, 0.79]:
			_box(hinge, Vector3(0, height * rail, -side * span * 0.5), Vector3(thickness + 0.07, 0.11, span), wood.darkened(0.21))
		_box(hinge, Vector3(0, height * 0.72, -side * (span - 0.17)), Vector3(thickness + 0.12, 0.21, 0.17), tint.darkened(0.34))
		if design > 0:
			for face: float in [-1, 1]:
				var x := face * (thickness * 0.5 + 0.035)
				_beam(hinge, Vector3(x, height * 0.33, -side * span * 0.10), Vector3(x, height * 0.78, -side * span * 0.89), 0.072, wood.darkened(0.18))
		return
	var leaves := iron.darkened(0.10) if stage >= 3 else wood
	for i: int in range(BOARD_COUNT):
		var fraction := (i + 0.5) / BOARD_COUNT
		var top := height * (0.94 + 0.26 * sin(fraction * PI * 0.5))
		var end := -side * (i + 0.5) * board_width
		var plank_color := leaves.lightened(float(i % 3) * 0.061)
		var panel := _box(hinge, Vector3(0, (top + board_base) * 0.5, end),
			Vector3(thickness, top - board_base, board_width - 0.012), plank_color)
		if stage < 3:
			_surface(panel, 1)
		else:
			var metal := panel.material_override as StandardMaterial3D
			metal.metallic = 0.53
			metal.roughness = 0.51
		var cap := _box(hinge, Vector3(0, top, end), Vector3(thickness + 0.075, 0.085, board_width + 0.014), iron)
		var slope := height * 0.26 * PI * 0.5 * cos(fraction * PI * 0.5) / span
		cap.rotation.x = atan(slope) * side
	var stile_height := height * 1.09
	_surface(_box(hinge, Vector3(0, stile_height * 0.5 + 0.13, -side * (span - 0.065)),
		Vector3(thickness + 0.06, stile_height, 0.13), leaves.darkened(0.24)), 1)
	var middle := -side * span * 0.5
	for face: float in [-1.0, 1.0]:
		var surface := face * (thickness * 0.5 + 0.034)
		var brace := _box(hinge, Vector3(surface, height * 0.57, middle), Vector3(0.072, 0.121, Vector2(span * 0.78, height * 0.43).length()), iron)
		brace.rotation.x = atan2(height * 0.43 * side, span * 0.78)
		for rail: float in [0.30, 0.79]:
			_box(hinge, Vector3(surface, height * rail, middle), Vector3(0.088, 0.135 + stage * 0.012, span), iron)
		if stage >= 2:
			_box(hinge, Vector3(surface, 0.27, middle), Vector3(0.105, 0.24, span - 0.08), iron.lightened(0.06))
		if stage == 3:
			for index: int in range(2 + design):
				var z := -side * span * float(index + 1) / (3 + design)
				_box(hinge, Vector3(surface, height * 0.59, z), Vector3(0.115, height * 0.87, 0.08), iron.lightened(0.20))
		if stage == 4:
			for index: int in range(3 + design):
				var z := -side * span * (index + 1) / (4 + design)
				var rune := _box(hinge, Vector3(surface + face * 0.052, height * 0.43, z), Vector3(0.038, 0.11, 0.065), tint.lightened(0.42))
				rune.rotation.x = PI * 0.25
		for rivet: int in range(level + 2):
			var z := -side * lerpf(0.19, span - 0.17, float(rivet) / (level + 1))
			var y := height * (0.30 if rivet % 2 == 0 else 0.79)
			_ellipsoid(hinge, Vector3(surface + face * 0.047, y, z), Vector3(0.045, 0.05, 0.05), TRIM.lerp(iron, 0.36))
		var badge := _box(hinge, Vector3(surface + face * 0.05, height * 0.62, middle),
			Vector3(0.055, 0.26 if stage < 4 else 0.43, 0.25 if stage < 4 else 0.43), tint.darkened(0.22))
		if stage == 4:
			badge.rotation.x = PI * 0.25
			_box(hinge, Vector3(surface + face * 0.088, height * 0.62, middle), Vector3(0.035, 0.28, 0.032), COPPER)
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


static func tower_height(kind: String, level: int) -> float:
	var rank := float(level - 1)
	match kind:
		"cannon":
			return 1.09 + rank * 0.065
		"fire", "poison":
			return 2.00 + rank * 0.094
		"frost", "arcane":
			return 2.51 + rank * 0.105
	return 2.52 + rank * 0.085


static func _make_tower(parent: Node3D, kind: String, size: Vector3, color: Color, level: int) -> void:
	var model := Node3D.new()
	model.name = "TowerModel"
	model.scale = Vector3(size.x, 1, size.z)
	parent.add_child(model)
	var height := tower_height(kind, level)
	match kind:
		"cannon":
			_cannon_emplacement(model, height, level)
		"frost":
			_ice_tower(model, height, color, level)
		"fire":
			_fire_furnace(model, height, color, level)
		"arcane":
			_arcane_obelisk(model, height, color, level)
		"poison":
			_alchemy_tower(model, height, color, level)
		_:
			_ballista_tower(model, height, color, level, kind == "watch")
	var muzzle := model.find_child("Muzzle", true, false) as Marker3D
	if muzzle != null:
		parent.set_meta("tower_muzzle", muzzle)
	for part: String in ["TowerWeapon", "RecoilSlide", "TowerCrystal", "LoadedBolt"]:
		var moving_part := model.find_child(part, true, false) as Node3D
		if moving_part != null:
			parent.set_meta(part, moving_part)


static func _stone_plinth(parent: Node3D, height: float, stone: Color, rings: int = 2) -> void:
	var course := height / rings
	for row: int in range(rings):
		var radius := 0.58 - row * 0.047
		var y := (row + 0.5) * course
		_surface(_frustum(parent, Vector3(0, y, 0), radius - 0.019, radius, course * 0.95, stone.lightened(row * 0.06), 8), 0)
		for index: int in range(8):
			var angle := index * TAU / 8.0 + row * PI / 8.0
			var key_stone := _box(parent, Vector3(sin(angle) * radius * 0.91, y, cos(angle) * radius * 0.91), Vector3(0.126, course * 0.68, 0.074), stone.lightened(0.13))
			key_stone.rotation.y = angle


static func _tower_joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	joint.position = at
	parent.add_child(joint)
	return joint


static func _tower_mouth(parent: Node3D, at: Vector3) -> void:
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = at
	parent.add_child(muzzle)


static func _cast_metal(mesh: MeshInstance3D, sheen: float = 0.55) -> MeshInstance3D:
	var material := mesh.material_override as StandardMaterial3D
	material.metallic = sheen
	material.roughness = 0.51
	return mesh


static func _charged_tower_part(mesh: MeshInstance3D, power: float = 0.72) -> void:
	var material := mesh.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = power


static func _cannon_emplacement(parent: Node3D, height: float, level: int) -> void:
	var iron := Color("#424b56")
	var pedestal := height - 0.72
	_stone_plinth(parent, pedestal, Color("#6a6b63"), 2 if level < 4 else 3)
	_surface(_frustum(parent, Vector3(0, pedestal - 0.025, 0), 0.51, 0.54, 0.088, STONE.lightened(0.15), 8), 0)
	var base := _frustum(parent, Vector3(0, pedestal + 0.041, 0), 0.366, 0.39, 0.09, iron, 12)
	_cast_metal(base)
	for index: int in range(8):
		var angle := index * TAU / 8.0
		_frustum(parent, Vector3(cos(angle) * 0.351, pedestal + 0.091, sin(angle) * 0.351), 0.021, 0.023, 0.034, TRIM, 6)
	var carriage := _tower_joint(parent, "TowerWeapon", Vector3.UP * (pedestal + 0.31))
	var wheel_radius := 0.195 + level * 0.009
	for side: int in [-1, 1]:
		var bracket := _surface_cannon_bracket(carriage, side, level)
		var axle := Vector3(side * 0.329, -0.07, 0.109)
		var rim := TorusMesh.new()
		rim.inner_radius = wheel_radius - 0.039
		rim.outer_radius = wheel_radius
		rim.rings = 16
		rim.ring_segments = 8
		var wheel := _part(carriage, rim, axle, iron)
		wheel.rotation.z = PI * 0.5
		_cast_metal(wheel)
		for spoke: int in range(6):
			var angle := spoke * TAU / 6.0
			_beam(carriage, axle, axle + Vector3(0, cos(angle), sin(angle)) * (wheel_radius - 0.023), 0.031, TIMBER.lightened(0.27))
		_cast_metal(_frustum(carriage, axle, 0.074, 0.074, 0.112, TRIM.darkened(0.28), 8)).rotation.z = PI * 0.5
		if level >= 3:
			_beam(carriage, bracket + Vector3(0, -0.033, 0.155), Vector3(side * 0.21, -0.24, 0.50), 0.083, iron)
	var barrel := _tower_joint(carriage, "RecoilSlide", Vector3.ZERO)
	var length := 1.05 + (level - 1) * 0.045
	var bore := 0.109 + level * 0.009
	var tip := -length * 0.76
	var back := length * 0.24
	_cast_metal(_frustum(barrel, Vector3(0, 0, (back + tip + 0.18) * 0.5), bore + 0.044, bore + 0.078, length - 0.18, iron, 16)).rotation.x = -PI * 0.5
	_cast_metal(_ellipsoid(barrel, Vector3(0, 0, back), Vector3(bore * 3.04, bore * 2.99, 0.145), iron))
	for index: int in range(3 + (level >> 1)):
		var z := lerpf(back - 0.04, tip + 0.15, float(index) / (2 + (level >> 1)))
		var radius := lerpf(bore + 0.087, bore + 0.060, (back - z) / (back - tip))
		_cast_metal(_frustum(barrel, Vector3(0, 0, z), radius, radius, 0.043, TRIM.lerp(COPPER, 0.35), 16)).rotation.x = -PI * 0.5
	_cannon_muzzle(barrel, tip, bore, iron)
	_frustum(barrel, Vector3(0, 0, tip + 0.17), bore, bore, 0.012, Color("#171719"), 16).rotation.x = -PI * 0.5
	_tower_mouth(barrel, Vector3(0, 0, tip - 0.090))


static func _cannon_muzzle(barrel: Node3D, tip: float, bore: float, iron: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(16):
		var a := Vector3(cos(index * TAU / 16.0), sin(index * TAU / 16.0), 0)
		var b := Vector3(cos((index + 1) * TAU / 16.0), sin((index + 1) * TAU / 16.0), 0)
		var lip := Vector3.BACK * tip
		var collar := Vector3.BACK * (tip + 0.19)
		var outer := bore + 0.075
		var rim_a := a * outer + lip
		var rim_b := b * outer + lip
		var inner_a := a * bore + lip
		var inner_b := b * bore + lip
		var rear_a := a * (outer - 0.029) + collar
		var rear_b := b * (outer - 0.029) + collar
		var throat_a := a * bore + collar
		var throat_b := b * bore + collar
		for point: Vector3 in [rim_b, rim_a, inner_a, rim_b, inner_a, inner_b,
			rim_a, rim_b, rear_b, rim_a, rear_b, rear_a, inner_b, inner_a, throat_a, inner_b, throat_a, throat_b]:
			surface.add_vertex(point)
	surface.generate_normals()
	var mouth := _part(barrel, surface.commit(), Vector3.ZERO, iron.lightened(0.20))
	_cast_metal(mouth)
	var material := mouth.material_override as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _surface_cannon_bracket(carriage: Node3D, side: int, level: int) -> Vector3:
	var at := Vector3(side * 0.202, -0.074, 0.056)
	var beam := _box(carriage, at, Vector3(0.122, 0.225, 0.60 + level * 0.025), TIMBER.lightened(0.18))
	beam.rotation.x = 0.13
	_surface(beam, 1)
	for end: float in [-0.20, 0.22]:
		_cast_metal(_box(carriage, at + Vector3(side * 0.055, 0.011, end), Vector3(0.034, 0.223, 0.080), METAL))
		_box(carriage, at + Vector3(side * 0.079, 0.050, end), Vector3(0.022, 0.025, 0.031), COPPER)
	return at


static func _ballista_tower(parent: Node3D, height: float, tint: Color, level: int, watch: bool) -> void:
	var wood := TIMBER.lerp(Color("#947254"), 0.51)
	var deck := height - (0.67 if watch else 0.38)
	_stone_plinth(parent, 0.34 + level * 0.024, STONE)
	if level >= 3:
		_surface(_frustum(parent, Vector3(0, deck * 0.46, 0), 0.32, 0.41, deck * 0.72, STONE.darkened(0.07), 6), 0)
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.32, 0.32]:
			_beam(parent, Vector3(x * 1.13, 0.33, z * 1.13), Vector3(x, deck, z), 0.123, wood.darkened(0.15))
		_beam(parent, Vector3(x, 0.48, -0.32), Vector3(x, deck - 0.04, 0.32), 0.069, wood)
		_beam(parent, Vector3(x, 0.48, 0.32), Vector3(x, deck - 0.04, -0.32), 0.069, wood)
	for side: float in [-1, 1]:
		_beam(parent, Vector3(side * 0.147, 0.2, 0.50), Vector3(side * 0.147, deck - 0.02, 0.395), 0.046, wood.lightened(0.11))
	for rung: int in range(8):
		_box(parent, Vector3(0, lerpf(0.38, deck - 0.14, float(rung) / 7.0), lerpf(0.50, 0.405, float(rung) / 7.0)), Vector3(0.328, 0.034, 0.041), wood)
	for plank: int in range(5):
		_surface(_box(parent, Vector3((plank - 2) * 0.201, deck, 0), Vector3(0.194, 0.127, 1.015), wood.lightened(float(plank % 3) * 0.06)), 1)
	for side: int in [-1, 1]:
		for z: float in [-0.44, 0.44]:
			_box(parent, Vector3(side * 0.47, deck + 0.075, z), Vector3(0.108, 0.26, 0.108), wood.darkened(0.12))
		_box(parent, Vector3(side * 0.47, deck + 0.169, 0), Vector3(0.095, 0.084, 0.994), wood)
		_box(parent, Vector3(side * 0.47, deck - 0.15, 0.08), Vector3(0.031, 0.34, 0.24), tint)
	if watch:
		var lamp := _tower_joint(parent, "BeaconCage", Vector3.UP * (deck + 0.37))
		_charged_tower_part(_ellipsoid(lamp, Vector3.ZERO, Vector3(0.284, 0.337, 0.284), Color("#f3c76f")))
		for index: int in range(6):
			var angle := TAU * index / 6.0
			_box(lamp, Vector3(cos(angle) * 0.18, 0, sin(angle) * 0.18), Vector3(0.045, 0.422, 0.043), METAL)
		_frustum(lamp, Vector3.UP * 0.243, 0.039, 0.234, 0.173, METAL, 6)
		return
	var weapon := _tower_joint(parent, "TowerWeapon", Vector3.UP * (deck + 0.228))
	_box(weapon, Vector3(0, -0.092, 0.034), Vector3(0.29, 0.123, 0.386), wood.darkened(0.15))
	_surface(_box(weapon, Vector3(0, 0, -0.035), Vector3(0.145, 0.087, 0.655), wood), 1)
	for side: int in [-1, 1]:
		var limb := Vector3(side * (0.395 + level * 0.020), 0.018, 0.094)
		var joint := Vector3(side * 0.22, 0.025, -0.173)
		_beam(weapon, Vector3(0, 0.014, -0.219), joint, 0.075, COPPER.darkened(0.26))
		_beam(weapon, joint, limb, 0.069, wood)
		_beam(weapon, limb, Vector3(0, 0.048, 0.235), 0.011, Color("#ddd0aa"))
		_frustum(weapon, Vector3(side * 0.107, -0.023, 0.145), 0.045, 0.045, 0.073, METAL, 8).rotation.z = PI * 0.5
	var bolt := _tower_joint(weapon, "LoadedBolt", Vector3(0, 0.064, 0))
	_beam(bolt, Vector3(0, 0, 0.15), Vector3(0, 0, -0.329), 0.026, TIMBER.lightened(0.26))
	_frustum(bolt, Vector3(0, 0, -0.35), 0.004, 0.040, 0.11, TRIM, 4).rotation.x = -PI * 0.5
	_tower_mouth(weapon, Vector3(0, 0.065, -0.40))


static func _ice_tower(parent: Node3D, height: float, tint: Color, level: int) -> void:
	var stone := Color("#596c78")
	var crown_height := height * 0.72
	_stone_plinth(parent, 0.37, stone)
	_surface(_frustum(parent, Vector3(0, height * 0.37, 0), 0.26, 0.39, height * 0.63, stone, 6), 0)
	for index: int in range(6):
		var angle := index * TAU / 6.0
		var axis := Vector3(cos(angle), 0, sin(angle))
		_beam(parent, axis * 0.44 + Vector3.UP * 0.32, axis * 0.297 + Vector3.UP * crown_height, 0.066, stone.lightened(0.20))
		if index % 2 == 0:
			_crystal(parent, axis * 0.40 + Vector3.UP * 0.53, 0.087, height * 0.35, tint, cos(angle) * 0.12)
		for row: int in range(2 + (level >> 1)):
			var glyph := _box(parent, axis * (0.364 - row * 0.021) + Vector3.UP * (height * 0.32 + row * 0.17), Vector3(0.047, 0.097, 0.035), tint.lightened(0.22))
			glyph.rotation = Vector3(0.14, PI * 0.5 - angle, PI * 0.25)
			_charged_tower_part(glyph, 0.48)
	_frustum(parent, Vector3.UP * crown_height, 0.44, 0.292, 0.125, stone.lightened(0.20), 8)
	var crown := _tower_joint(parent, "TowerCrystal", Vector3.UP * crown_height)
	_crystal(crown, Vector3.UP * 0.03, 0.173 + level * 0.009, height * 0.24, tint.lightened(0.34))
	for index: int in range(4 + (level >> 1)):
		var angle := float(index) * TAU / (4 + (level >> 1))
		var shard := _crystal(crown, Vector3(cos(angle) * 0.268, 0.051, sin(angle) * 0.268), 0.061, height * 0.125, tint)
		shard.rotation = Vector3(sin(angle) * 0.46, angle, -cos(angle) * 0.46)
	_tower_mouth(parent, Vector3.UP * (crown_height + 0.27))


static func _fire_furnace(parent: Node3D, height: float, tint: Color, level: int) -> void:
	var brick := Color("#875544")
	var iron := Color("#443a3a")
	_stone_plinth(parent, 0.32, Color("#65544e"))
	_surface(_frustum(parent, Vector3.UP * (height * 0.36), 0.39, 0.463, height * 0.57, brick, 8), 0)
	for y: float in [0.41, height * 0.58, height * 0.69]:
		_cast_metal(_frustum(parent, Vector3.UP * y, 0.485, 0.485, 0.072, iron, 8))
	for side: int in [-1, 1]:
		var z := side * 0.43
		_box(parent, Vector3(0, height * 0.37, z), Vector3(0.43, 0.41, 0.085), iron)
		_charged_tower_part(_box(parent, Vector3(0, height * 0.36, z + side * 0.055), Vector3(0.265, 0.261, 0.020), tint.darkened(0.05)), 0.97)
		for bar: int in range(5):
			_cast_metal(_box(parent, Vector3((bar - 2) * 0.062, height * 0.36, z + side * 0.066), Vector3(0.031, 0.285, 0.030), iron))
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.31, 0.31]:
			_beam(parent, Vector3(x * 1.10, 0.30, z * 1.09), Vector3(x, height * 0.69, z), 0.078, iron)
	var brazier := _tower_joint(parent, "TowerCrystal", Vector3.UP * height * 0.71)
	_cast_metal(_frustum(brazier, Vector3.UP * 0.068, 0.432, 0.294, 0.20, iron, 10))
	_charged_tower_part(_frustum(brazier, Vector3.UP * 0.181, 0.365, 0.333, 0.065, tint.darkened(0.17), 10))
	for index: int in range(6 + level):
		var angle := index * 2.4
		var flame := _frustum(brazier, Vector3(cos(angle) * 0.133, 0.238 + (index % 3) * 0.035, sin(angle) * 0.133), 0.003, 0.10, 0.178 + (index % 4) * 0.048, tint.lerp(Color("#ffd16f"), 0.24 + (index % 3) * 0.23), 5)
		flame.rotation.z = cos(angle) * 0.28
		_charged_tower_part(flame, 1.11)
	_tower_mouth(parent, Vector3.UP * (height * 0.71 + 0.31))


static func _arcane_obelisk(parent: Node3D, height: float, tint: Color, level: int) -> void:
	var stone := Color("#524761")
	var socket := Vector3.UP * height * 0.75
	_stone_plinth(parent, 0.43, stone, 3)
	_surface(_frustum(parent, Vector3.UP * height * 0.35, 0.184, 0.345, height * 0.48, stone, 5), 0)
	for index: int in range(5):
		var angle := index * TAU / 5.0
		var along := Vector3(cos(angle), 0, sin(angle))
		var elbow := along * 0.36 + socket * 0.71
		_beam(parent, along * 0.377 + Vector3.UP * 0.405, elbow, 0.139, stone.lightened(0.16))
		_beam(parent, elbow, along * 0.296 + socket, 0.102, stone.lightened(0.18))
		_charged_tower_part(_box(parent, elbow + along * 0.065, Vector3(0.062, 0.105, 0.060), tint), 0.84)
	_frustum(parent, socket - Vector3.UP * 0.093, 0.37, 0.19, 0.122, stone, 8)
	var rings := _tower_joint(parent, "TowerCrystal", socket + Vector3.UP * 0.262)
	_charged_tower_part(_ellipsoid(rings, Vector3.ZERO, Vector3.ONE * (0.332 + level * 0.042), tint.lightened(0.30)), 0.96)
	for index: int in range(2 + (level >> 1)):
		var halo := TorusMesh.new()
		halo.inner_radius = 0.282 + index * 0.038
		halo.outer_radius = halo.inner_radius + 0.029
		halo.ring_segments = 24
		halo.rings = 8
		var ring := _part(rings, halo, Vector3.ZERO, COPPER.lerp(tint, 0.38))
		ring.rotation = Vector3(0.56 + index * 0.81, index * 0.59, index * 0.85)
		_cast_metal(ring)
	for index: int in range(3 + (level >> 1)):
		var angle := index * TAU / (3 + (level >> 1))
		_crystal(rings, Vector3(cos(angle) * 0.412, -0.055, sin(angle) * 0.413), 0.043, 0.142, tint.lightened(0.21), angle * 0.3)
	_tower_mouth(parent, rings.position)


static func _alchemy_tower(parent: Node3D, height: float, tint: Color, level: int) -> void:
	var copper := Color("#ab774b")
	var iron := Color("#4b503b")
	var content := tint.lerp(Color("#a8ed62"), 0.29)
	_stone_plinth(parent, 0.30, Color("#627058"))
	_surface(_frustum(parent, Vector3.UP * 0.59, 0.425, 0.46, 0.55, iron, 8), 3)
	for side: int in [-1, 1]:
		var panel := Vector3(0, 0.559, side * 0.41)
		_box(parent, panel, Vector3(0.380, 0.27, 0.065), iron.darkened(0.22))
		for x: float in [-0.154, 0.154]:
			for y: float in [-0.101, 0.101]:
				_box(parent, panel + Vector3(x, y, side * 0.044), Vector3(0.041, 0.041, 0.027), copper)
		var x := side * 0.265
		var gas := _frustum(parent, Vector3(x, height * 0.55, 0.06), 0.167, 0.166, height * 0.53, content.darkened(0.22), 10)
		_cast_metal(gas, 0.27)
		for y: float in [height * 0.29, height * 0.46, height * 0.79]:
			_cast_metal(_frustum(parent, Vector3(x, y, 0.06), 0.175, 0.180, 0.06, copper, 10))
		_charged_tower_part(_box(parent, Vector3(x, height * 0.55, -0.107), Vector3(0.059, height * 0.29, 0.029), content), 0.62)
		_beam(parent, Vector3(x, height * 0.82, 0.06), Vector3(side * 0.14, height * 0.90, 0.035), 0.064, copper)
		if level >= 3:
			_beam(parent, Vector3(x, 0.40, 0.245), Vector3(x, height * 0.69, 0.334), 0.086, copper)
	_charged_tower_part(_ellipsoid(parent, Vector3(0, 0.59, -0.462), Vector3(0.20, 0.20, 0.098), content.lightened(0.13)), 0.53)
	var valve := _frustum(parent, Vector3(0, 0.57, 0.476), 0.108, 0.108, 0.052, copper, 8)
	valve.rotation.x = PI * 0.5
	_beam(parent, Vector3(0, 0.44, 0.509), Vector3(0, 0.71, 0.509), 0.039, copper.darkened(0.22))
	_frustum(parent, Vector3.UP * height * 0.84, 0.145, 0.191, 0.108, iron, 8)
	var nozzle := _tower_joint(parent, "TowerWeapon", Vector3.UP * height * 0.90)
	_cast_metal(_frustum(nozzle, Vector3(0, 0, -0.13), 0.084, 0.060, 0.28, copper, 10)).rotation.x = -PI * 0.5
	_frustum(nozzle, Vector3(0, 0, -0.27), 0.096, 0.106, 0.054, iron, 8).rotation.x = -PI * 0.5
	_charged_tower_part(_ellipsoid(nozzle, Vector3(0, 0, -0.303), Vector3(0.095, 0.095, 0.045), content), 0.95)
	_tower_mouth(nozzle, Vector3(0, 0, -0.34))

static func make_lumber_load(rig: Node3D) -> Node3D:
	var cargo := Node3D.new()
	var torso: Node3D = rig.get_meta("torso")
	torso.add_child(cargo)
	cargo.name = "CarriedTimber"
	cargo.position = Vector3(0, 0.16, 0.24)
	make_timber_bundle(cargo)
	cargo.hide()
	return cargo


static func make_timber_bundle(parent: Node3D) -> void:
	var tint := Color("#c39358")
	for index: int in range(3):
		var position := Vector3(0, (index - 1) * 0.092, (index % 2) * 0.025)
		var beam := _box(parent, position, Vector3(0.68 - index * 0.043, 0.084, 0.13), tint.lightened(index * 0.12))
		beam.name = "Beam%d" % (index + 1)
		_surface(beam, 1)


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
	if parent.has_meta("TowerCrystal"):
		var crystal: Node3D = parent.get_meta("TowerCrystal")
		crystal.rotation.y = phase * 0.055
		crystal.scale = Vector3.ONE * (1.0 + 0.18 * recoil)
	if not parent.has_meta("TowerWeapon"):
		return
	var weapon: Node3D = parent.get_meta("TowerWeapon")
	var pitch := 0.0
	if target is Vector3:
		var local := weapon.get_parent_node_3d().to_local(target) - weapon.position
		weapon.rotation.y = atan2(-local.x, -local.z)
		pitch = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.43, 0.28)
	if parent.has_meta("RecoilSlide"):
		var barrel: Node3D = parent.get_meta("RecoilSlide")
		barrel.position.z = recoil * 0.22
		barrel.rotation.x = pitch + recoil * 0.09
	else:
		weapon.rotation.x = pitch + recoil * 0.06
	if parent.has_meta("LoadedBolt"):
		var bolt: Node3D = parent.get_meta("LoadedBolt")
		bolt.visible = recoil < 0.42
		bolt.position.z = recoil * 0.13


static func tower_muzzle(parent: Node3D) -> Vector3:
	if parent.has_meta("tower_muzzle"):
		var muzzle: Marker3D = parent.get_meta("tower_muzzle")
		return muzzle.global_position
	return parent.global_position + Vector3.UP * 1.1
