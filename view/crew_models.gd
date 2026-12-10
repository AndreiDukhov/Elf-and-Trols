extends RefCounted

const Details := preload("res://view/scene_details.gd")
const Character := preload("res://view/character_mesh.gd")
const Surface := preload("res://view/model_surface.gd")
const Finish := Surface.Finish
const SKIN := Color("#d3aa88")
const LEATHER := Color("#664b3b")
const DARK_IRON := Color("#303e48")
const STEEL := Color("#8c9ca3")
const BRASS := Color("#bf9156")
const WOOD := Color("#78583e")

const ENGINEERS := ["Joiner", "Artificer", "RepairMech"]
const INFANTRY := ["Militia", "Swordsman", "SiegeKnight", "CitadelGuardian"]
const PROFILES := {
	"Joiner": {"height": 1.09, "radius": 0.30, "hip": 0.43, "stance": 0.125, "knee": 0.20, "shoulder": Vector2(0.20, 0.29), "elbow": 0.175, "weight": 0.78},
	"Artificer": {"height": 1.32, "radius": 0.28, "hip": 0.56, "stance": 0.103, "knee": 0.25, "shoulder": Vector2(0.16, 0.35), "elbow": 0.215, "weight": 0.80},
	"RepairMech": {"height": 1.47, "radius": 0.43, "hip": 0.56, "stance": 0.26, "knee": 0.245, "shoulder": Vector2(0.35, 0.35), "elbow": 0.27, "weight": 1.24},
	"Militia": {"height": 1.27, "radius": 0.26, "hip": 0.55, "stance": 0.10, "knee": 0.235, "shoulder": Vector2(0.155, 0.34), "elbow": 0.20, "weight": 0.70},
	"Swordsman": {"height": 1.36, "radius": 0.31, "hip": 0.56, "stance": 0.125, "knee": 0.245, "shoulder": Vector2(0.21, 0.37), "elbow": 0.19, "weight": 0.92},
	"SiegeKnight": {"height": 1.80, "radius": 0.43, "hip": 0.72, "stance": 0.21, "knee": 0.32, "shoulder": Vector2(0.34, 0.46), "elbow": 0.275, "weight": 1.48},
	"CitadelGuardian": {"height": 2.19, "radius": 0.47, "hip": 0.89, "stance": 0.24, "knee": 0.38, "shoulder": Vector2(0.38, 0.52), "elbow": 0.300, "weight": 1.68},
	"Goblin": {"height": 0.79, "radius": 0.24, "hip": 0.34, "stance": 0.09, "knee": 0.155, "shoulder": Vector2(0.145, 0.23), "elbow": 0.14, "weight": 0.6}
}


static func make(parent: Node3D, engineer: bool, tier: int, team: Color) -> Node3D:
	var roster := ENGINEERS if engineer else INFANTRY
	var model: String = roster[clampi(tier - 1, 0, roster.size() - 1)]
	var profile: Dictionary = PROFILES[model]
	var rig := _jointed_model(parent, model, profile)
	match model:
		"Joiner":
			_joiner(rig, team, profile)
		"Artificer":
			_artificer(rig, team, profile)
		"RepairMech":
			_repair_mech(rig, team, profile)
		"Militia":
			_militia(rig, team, profile)
		"Swordsman":
			_swordsman(rig, team, profile)
		"SiegeKnight", "CitadelGuardian":
			_siege_knight(rig, team, profile, model == "CitadelGuardian")
	return rig


static func make_raid(parent: Node3D, amount: int, tier: int) -> Node3D:
	var troop := _mount(parent, Vector3.ZERO, "GoblinRaid")
	troop.set_meta("pick_radius", 0.52)
	troop.set_meta("model_height", 1.15)
	for index: int in range(amount):
		var rig := _jointed_model(troop, "Goblin%d" % index, PROFILES["Goblin"])
		var angle := index * TAU / amount
		rig.position = Vector3(sin(angle), 0.0, -cos(angle)) * 0.34
		var torso: Node3D = rig.get_meta("torso")
		var vest := Color("#6b4935") if tier == 5 else Color("#5d3537")
		_human_limbs(rig, PROFILES["Goblin"], LEATHER, DARK_IRON, 0.084)
		Details._frustum(torso, Vector3(0, 0.115, 0), 0.105, 0.132, 0.29, vest, 6).scale.z = 0.75
		var skin := Color("#9ba869")
		var head := _mount(torso, Vector3(0, 0.327, -0.044), "GoblinHead")
		Character.face(head, Vector3(0.197, 0.180, 0.175), skin, true)
		Details._frustum(head, Vector3(0, 0.067, 0.012), 0.029, 0.110, 0.118, DARK_IRON if tier == 6 else WOOD, 6)
		for side: int in [-1, 1]:
			var ear := Details._frustum(head, Vector3(side * 0.124, 0.016, 0), 0.005, 0.037, 0.131, skin, 4)
			ear.rotation.z = -side * 1.02
		var weapon := _hand(rig, PROFILES["Goblin"], 1, "RaidBlade")
		_blade(weapon, 0.27, 0.068, BRASS if tier == 6 else STEEL)
	return troop


static func animate_raid(troop: Node3D, motion: Vector2, facing: Vector2, tick: float, swing: int) -> void:
	for index: int in range(troop.get_child_count()):
		var goblin := troop.get_child(index) as Node3D
		Details.animate_unit(goblin, motion, facing, tick + index * 0.58)
		var age := tick - swing - index * 0.54
		if age >= 0.0 and age < 8.0:
			Details.animate_swing(goblin, facing, clampf((age + 1.5) / 8.0, 0.0, 1.0), 0.30)


static func _jointed_model(parent: Node3D, model: String, profile: Dictionary) -> Node3D:
	var rig := _mount(parent, Vector3.ZERO, model)
	rig.rotation.y = PI
	var hip: float = profile["hip"]
	var shoulder: Vector2 = profile["shoulder"]
	var torso := _mount(rig, Vector3.UP * hip, "Torso")
	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side: int in [-1, 1]:
		var suffix := "Left" if side < 0 else "Right"
		var leg := _mount(rig, Vector3(side * float(profile["stance"]), hip, 0), suffix + "Hip")
		legs.append(leg)
		knees.append(_mount(leg, Vector3.DOWN * float(profile["knee"]), suffix + "Knee"))
		var arm := _mount(torso, Vector3(shoulder.x * side, shoulder.y, 0), suffix + "Shoulder")
		arms.append(arm)
		elbows.append(_mount(arm, Vector3.DOWN * float(profile["elbow"]), suffix + "Elbow"))
	Details.bind_unit_pose(rig, torso, legs, knees, arms, elbows, float(profile["weight"]))
	rig.set_meta("pick_radius", profile["radius"])
	rig.set_meta("model_height", profile["height"])
	return rig


static func _joiner(rig: Node3D, team: Color, profile: Dictionary) -> void:
	var torso: Node3D = rig.get_meta("torso")
	_human_limbs(rig, profile, Color("#b39973"), Color("#524437"), 0.112)
	Character.piece(torso,Vector3(0,0.15,0.006),Vector3(0.41,0.43,0.27),"jerkin",team.lerp(LEATHER,0.56),Finish.LINEN)
	var apron := _mount(torso, Vector3(0, 0.08, -0.151), "LeatherApron")
	_panel(apron, Vector3.ZERO, 0.25, 0.49, [Vector2(-0.31, 0.50), Vector2(0.31, 0.50),
		Vector2(0.51, -0.46), Vector2(0.35, -0.51), Vector2(-0.52, -0.47)], LEATHER)
	Details._box(torso, Vector3(0, 0.02, -0.163), Vector3(0.31, 0.043, 0.060), BRASS.darkened(0.24))
	var head := _face(torso, Vector3(0, 0.451, -0.044), Vector3(0.211, 0.227, 0.197))
	Details._ellipsoid(head, Vector3(0, -0.082, -0.038), Vector3(0.173, 0.115, 0.15), Color("#5c3a2c"))
	Details._ellipsoid(head, Vector3(-0.03, 0.107, 0.025), Vector3(0.25, 0.133, 0.23), team.darkened(0.40))
	Details._box(head, Vector3(-0.036, 0.047, -0.098), Vector3(0.201, 0.032, 0.13), LEATHER)
	var tool_case := _mount(torso, Vector3(0.025, 0.116, 0.17), "ToolChest")
	tool_case.rotation.z = -0.16
	Details._box(tool_case, Vector3.ZERO, Vector3(0.34, 0.24, 0.21), WOOD)
	Details._box(tool_case, Vector3(0, 0.117, 0), Vector3(0.36, 0.049, 0.22), LEATHER)
	for side: int in [-1, 1]:
		Details._box(tool_case, Vector3(side * 0.115, 0, 0.108), Vector3(0.035, 0.23, 0.026), BRASS)
	var mallet := _hand(rig, profile, 1, "WoodMallet")
	_mallet_handle(mallet, Vector3(0.04, 0.10, -0.33))
	Details._box(mallet, Vector3(0.04, 0.10, -0.33), Vector3(0.24, 0.14, 0.15), WOOD)
	for side: int in [-1, 1]:
		Details._box(mallet, Vector3(0.04 + side * 0.109, 0.10, -0.33), Vector3(0.035, 0.145, 0.156), DARK_IRON)


static func _artificer(rig: Node3D, team: Color, profile: Dictionary) -> void:
	var torso: Node3D = rig.get_meta("torso")
	_human_limbs(rig, profile, DARK_IRON, LEATHER, 0.091)
	Character.piece(torso,Vector3(0,0.155,0.02),Vector3(0.33,0.57,0.25),"jerkin",team.lerp(LEATHER,0.64),Finish.LEATHER)
	_panel(torso, Vector3(0, 0.19, -0.106), 0.235, 0.55, [Vector2(-0.37, 0.45), Vector2(0, 0.52),
		Vector2(0.37, 0.40), Vector2(0.52, -0.48), Vector2(-0.48, -0.46)], Color("#a97c4b"))
	for side: int in [-1, 1]:
		Details._box(torso, Vector3(side * 0.074, 0.15, -0.145), Vector3(0.031, 0.31, 0.038), DARK_IRON)
		Details._box(torso, Vector3(side * 0.069, 0.071, -0.166), Vector3(0.065, 0.062, 0.041), BRASS)
	var mask := _mount(torso, Vector3(0, 0.515, -0.014), "ForgingMask")
	Details._frustum(mask, Vector3(0, 0.074, 0), 0.032, 0.127, 0.18, LEATHER, 7)
	Details._frustum(mask, Vector3(0, -0.046, -0.005), 0.125, 0.074, 0.174, BRASS.darkened(0.17), 6)
	Details._box(mask, Vector3(0, -0.026, -0.102), Vector3(0.177, 0.058, 0.051), DARK_IRON)
	for side: int in [-1, 1]:
		Details._frustum(mask, Vector3(side * 0.050, -0.022, -0.136), 0.035, 0.035, 0.029, BRASS, 8).rotation.x = PI * 0.5
		Details._frustum(mask, Vector3(side * 0.050, -0.022, -0.152), 0.025, 0.025, 0.013, Color("#7db9b6"), 8).rotation.x = PI * 0.5
	var tank := _mount(torso, Vector3(0, 0.225, 0.19), "PressureTank")
	Details._frustum(tank, Vector3(0, 0.025, 0), 0.117, 0.117, 0.43, DARK_IRON, 10)
	Details._frustum(tank, Vector3(0, 0.251, 0), 0.061, 0.119, 0.089, BRASS, 8)
	for y: float in [-0.105, 0.158]:
		Details._frustum(tank, Vector3.UP * y, 0.129, 0.129, 0.041, BRASS, 10)
	Details._beam(tank, Vector3(0, 0.268, 0.032), Vector3(0.16, 0.18, -0.025), 0.042, BRASS)
	var wrench := _hand(rig, profile, 1, "ForgingWrench")
	Details._beam(wrench, Vector3.ZERO, Vector3(0, 0.11, -0.39), 0.055, STEEL)
	var jaws := _mount(wrench, Vector3(0, 0.11, -0.38), "OpenJaw")
	Details._gear_plate(jaws, PackedVector2Array([Vector2(-0.035, 0.03), Vector2(-0.095, -0.026), Vector2(-0.093, -0.117),
		Vector2(-0.045, -0.103), Vector2(-0.030, -0.053), Vector2(0.030, -0.053), Vector2(0.046, -0.103),
		Vector2(0.092, -0.116), Vector2(0.093, -0.025), Vector2(0.034, 0.029)]), 0.052, STEEL)


static func _militia(rig: Node3D, team: Color, profile: Dictionary) -> void:
	var torso: Node3D = rig.get_meta("torso")
	_human_limbs(rig, profile, Color("#afac91"), Color("#685745"), 0.079)
	Character.piece(torso, Vector3(0,0.19,0), Vector3(0.35,0.41,0.215),"jerkin",team.lerp(Color("#807459"),0.55),Finish.LINEN)
	Character.piece(torso, Vector3(0,-0.027,0),Vector3(0.35,0.27,0.22),"skirt",team.lerp(LEATHER,0.57),Finish.LINEN)
	_panel(torso, Vector3(0, -0.078, -0.094), 0.28, 0.29, [Vector2(-0.50, 0.50), Vector2(0.50, 0.50),
		Vector2(0.47, -0.43), Vector2(0.08, -0.50), Vector2(0, -0.18), Vector2(-0.09, -0.50), Vector2(-0.48, -0.43)], team.lightened(0.28))
	var mantle := Details._ellipsoid(torso, Vector3(-0.065, 0.327, 0.020), Vector3(0.40, 0.11, 0.28), team.darkened(0.39))
	mantle.rotation.z = 0.26
	var head := _face(torso, Vector3(0, 0.479, -0.039), Vector3(0.173, 0.222, 0.18))
	var hood := Details._ellipsoid(head,Vector3(0,0.060,0.019),Vector3(0.183,0.143,0.185),team.lerp(LEATHER,0.65))
	Surface.paint(hood,Finish.LINEN)
	for side: int in [-1, 1]:
		Details._ellipsoid(head, Vector3(side * 0.085, 0.016, 0.019), Vector3(0.068, 0.205, 0.19), team.darkened(0.34))
	var spear := _hand(rig, profile, 1, "Spear")
	Details._beam(spear, Vector3(0, -0.28, 0.23), Vector3(0, 0.41, -0.44), 0.035, WOOD)
	Details._beam(spear, Vector3(0, 0.289, -0.325), Vector3(0, 0.446, -0.474), 0.050, BRASS.darkened(0.14))
	var tip := _mount(spear, Vector3(0, 0.452, -0.478), "Spearhead")
	tip.rotation.x = PI * 0.244
	_panel(tip, Vector3(0, 0.104, 0), 0.13, 0.24, [Vector2(0, 0.5), Vector2(0.49, -0.08), Vector2(0.25, -0.46),
		Vector2(-0.25, -0.46), Vector2(-0.49, -0.08)], STEEL.lightened(0.23))
	var buckler := _hand(rig, profile, 0, "RoundBuckler")
	buckler.position += Vector3(-0.06, 0.075, -0.05)
	Details._frustum(buckler, Vector3.ZERO, 0.136, 0.143, 0.04, WOOD, 10).rotation.x = PI * 0.5
	Details._frustum(buckler, Vector3(0, 0, -0.032), 0.041, 0.060, 0.049, BRASS, 8).rotation.x = -PI * 0.5


static func _swordsman(rig: Node3D, team: Color, profile: Dictionary) -> void:
	var torso: Node3D = rig.get_meta("torso")
	_human_limbs(rig, profile, DARK_IRON, DARK_IRON.darkened(0.17), 0.113)
	Character.piece(torso,Vector3.UP*0.15,Vector3(0.46,0.45,0.29),"jerkin",STEEL,Finish.MAIL)
	var chest := _panel(torso, Vector3(0, 0.258, -0.126), 0.415, 0.316, [Vector2(-0.41, 0.47), Vector2(0, 0.26),
		Vector2(0.43, 0.47), Vector2(0.35, -0.27), Vector2(0, -0.51), Vector2(-0.34, -0.29)], STEEL, 0.062)
	chest.rotation.x += 0.16
	for row: int in range(3):
		Details._box(torso, Vector3(0, 0.12 - 0.061 * row, -0.104), Vector3(0.33 - row * 0.045, 0.05, 0.119), STEEL.darkened(0.08 + row * 0.05))
	_panel(torso, Vector3(0, -0.066, -0.167), 0.17, 0.26, [Vector2(-0.45, 0.50), Vector2(0.45, 0.50),
		Vector2(0.47, -0.36), Vector2(0, -0.50), Vector2(-0.47, -0.36)], team)
	var arms: Array = rig.get_meta("arms")
	for index: int in range(2):
		var shoulder := Details._frustum(arms[index], Vector3(0, 0.013, 0), 0.073, 0.132, 0.122, STEEL, 6)
		shoulder.rotation.z = 0.25 if index == 0 else -0.25
	var helm := _mount(torso, Vector3(0, 0.497, 0), "VisoredHelmet")
	Details._frustum(helm, Vector3.UP * 0.073, 0.06, 0.129, 0.156, STEEL, 7)
	Details._frustum(helm, Vector3.DOWN * 0.025, 0.130, 0.100, 0.135, DARK_IRON, 7)
	Details._box(helm, Vector3(0, 0.106, 0.031), Vector3(0.045, 0.13, 0.139), team.lightened(0.15))
	Details._box(helm, Vector3(0, -0.012, -0.112), Vector3(0.165, 0.040, 0.04), Color("#20262a"))
	Details._box(helm, Vector3(0, -0.028, -0.143), Vector3(0.037, 0.126, 0.038), STEEL)
	var sword := _hand(rig, profile, 1, "ArmingSword")
	_blade(sword, 0.50, 0.093, STEEL.lightened(0.18))
	var shield := _hand(rig, profile, 0, "KiteShield")
	shield.position += Vector3(-0.076, 0.061, -0.11)
	_shield(shield, 0.32, 0.53, team, false)


static func _repair_mech(rig: Node3D, team: Color, profile: Dictionary) -> void:
	var torso: Node3D = rig.get_meta("torso")
	var frame := _mount(torso, Vector3(0, 0.21, 0.035), "MechFrame")
	var brass := Color("#bd8850")
	_mech_legs(rig, profile, brass, true)
	var pod := _mount(frame, Vector3(0, 0.13, -0.062), "RoundedCockpit")
	Details._ellipsoid(pod, Vector3.ZERO, Vector3(0.56, 0.50, 0.57), brass.darkened(0.22))
	Details._ellipsoid(pod, Vector3(0, 0.067, -0.165), Vector3(0.43, 0.29, 0.30), Color("#325761"))
	Details._ellipsoid(pod, Vector3(0.037, 0.107, -0.273), Vector3(0.23, 0.077, 0.083), Color("#80b6b0"))
	Details._beam(pod, Vector3(-0.20, 0.027, -0.204), Vector3(0.20, 0.027, -0.204), 0.058, DARK_IRON)
	Details._frustum(frame, Vector3(0, -0.138, -0.025), 0.23, 0.222, 0.17, team.darkened(0.15), 8).scale.z = 0.84
	for side: int in [-1, 1]:
		var canister := Vector3(side * 0.19, 0.22, 0.31)
		Details._frustum(frame, canister, 0.099, 0.108, 0.49, DARK_IRON, 9)
		Details._frustum(frame, canister + Vector3.UP * 0.255, 0.060, 0.113, 0.10, brass, 8)
		for y: float in [-0.16, 0.123]:
			Details._frustum(frame, canister + Vector3.UP * y, 0.117, 0.117, 0.049, brass, 9)
	Details._beam(frame, Vector3(-0.24, 0.461, 0.15), Vector3(-0.31, 0.676, 0.18), 0.027, DARK_IRON)
	Details._frustum(frame, Vector3(-0.312, 0.673, 0.181), 0.046, 0.053, 0.072, Color("#e8a055"), 6)
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	_piston(arms[0], Vector3.DOWN * 0.25, 0.078, brass)
	_piston(elbows[0], Vector3.DOWN * 0.23, 0.064, STEEL)
	Details._frustum(arms[1], Vector3(0.032, 0, 0), 0.155, 0.155, 0.102, brass, 10).rotation.z = PI * 0.5
	_piston(arms[1], Vector3.DOWN * float(profile["elbow"]), 0.125, brass)
	var boom: Node3D = elbows[1]
	Details._box(boom, Vector3(0.015, -0.170, -0.12), Vector3(0.228, 0.144, 0.34), brass)
	Details._beam(boom, Vector3(0.12, -0.04, 0.06), Vector3(0.12, -0.19, -0.25), 0.051, STEEL)
	var claw := _mount(boom, Vector3(0.013, -0.181, -0.28), "HydraulicClaw")
	Details._frustum(claw, Vector3.ZERO, 0.10, 0.13, 0.125, DARK_IRON, 8).rotation.x = PI * 0.5
	for side: int in [-1, 1]:
		var hinge := Vector3(side * 0.085, 0, -0.024)
		var knuckle := Vector3(side * 0.178, 0, -0.142)
		Details._beam(claw, hinge, knuckle, 0.072, brass)
		Details._beam(claw, knuckle, Vector3(side * 0.105, 0, -0.253), 0.064, STEEL)


static func _siege_knight(rig: Node3D, team: Color, profile: Dictionary, guardian: bool) -> void:
	var torso: Node3D = rig.get_meta("torso")
	var frame := _mount(torso, Vector3.ZERO, "MechFrame")
	var trim := BRASS.lightened(0.27) if guardian else STEEL
	_mech_legs(rig, profile, trim, false)
	var armor := _mount(frame, Vector3(0, 0.30, -0.020), "KnightArmor")
	Character.piece(armor,Vector3.ZERO,Vector3(0.69,0.49,0.43),"jerkin",DARK_IRON.lightened(0.15),Finish.IRON)
	_panel(armor, Vector3(0, 0.032, -0.184), 0.59, 0.53, [Vector2(-0.44, 0.48), Vector2(0, 0.29), Vector2(0.44, 0.48),
		Vector2(0.49, 0.13), Vector2(0.24, -0.38), Vector2(0, -0.51), Vector2(-0.23, -0.38), Vector2(-0.49, 0.13)], STEEL, 0.14)
	Details._beam(armor, Vector3(0, 0.18, -0.272), Vector3(0, -0.20, -0.254), 0.058, team.lightened(0.19))
	var helm := _mount(frame, Vector3(0, 0.65, -0.026), "SlottedHelm")
	Details._frustum(helm, Vector3(0, 0.054, 0), 0.108, 0.194, 0.243, DARK_IRON, 6)
	Details._frustum(helm, Vector3(0, -0.055, 0), 0.179, 0.118, 0.161, STEEL, 6)
	Details._box(helm, Vector3(0, 0.027, -0.16), Vector3(0.242, 0.062, 0.048), Color("#202734"))
	for side: int in [-1, 1]:
		Details._box(helm, Vector3(side * 0.075, 0.028, -0.184), Vector3(0.079, 0.027, 0.012), Color("#9ae8ff"))
	var crest := _mount(frame, Vector3(0, 0.48, 0.245), "BackPennant")
	Details._beam(crest, Vector3.ZERO, Vector3(0.03, 0.58, 0.04), 0.034, STEEL)
	_panel(crest, Vector3(0.168, 0.43, 0.04), 0.295, 0.23, [Vector2(-0.50, 0.50), Vector2(0.50, 0.35),
		Vector2(0.28, 0), Vector2(0.49, -0.48), Vector2(-0.50, -0.39)], team, 0.025)
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	for index: int in range(2):
		var side := -1.0 if index == 0 else 1.0
		_piston(arms[index], Vector3.DOWN * float(profile["elbow"]), 0.105, STEEL)
		var shoulder := Details._frustum(arms[index], Vector3(side * 0.014, 0.025, 0), 0.119, 0.21, 0.154, STEEL, 6)
		shoulder.rotation.z = -side * 0.46
		Details._box(elbows[index], Vector3(side * 0.033, -0.128, -0.020), Vector3(0.198, 0.232, 0.225), DARK_IRON)
	var cleaver := _hand(rig, profile, 1, "Greatblade")
	if guardian:
		var grip_end := Vector3(0, 0.064, -0.65)
		_mallet_handle(cleaver, grip_end)
		Details._frustum(cleaver, grip_end, 0.16, 0.16, 0.36, trim, 6).rotation.z = PI * 0.5
		Details._frustum(cleaver, grip_end, 0.171, 0.171, 0.082, Color("#6aadb5"), 6).rotation.z = PI * 0.5
		Details._frustum(helm, Vector3.UP * 0.217, 0.014, 0.076, 0.165, trim, 5)
		for side: int in [-1, 1]:
			Details._beam(armor, Vector3(side * 0.23, -0.07, 0.05), Vector3(side * 0.41, 0.44, 0.17), 0.09, trim)
	else:
		_blade(cleaver, 0.73, 0.186, STEEL.lightened(0.16))
	var shield := _hand(rig, profile, 0, "TowerShield")
	shield.position += Vector3(-0.085, 0.117, -0.15)
	_shield(shield, 0.53 if guardian else 0.44, 0.81 if guardian else 0.68, team, true)


static func _human_limbs(rig: Node3D, profile: Dictionary, sleeves: Color, pants: Color, width: float) -> void:
	var legs: Array = rig.get_meta("legs")
	var knees: Array = rig.get_meta("knees")
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var knee: float = profile["knee"]
	var shin: float = profile["hip"] - knee
	var elbow: float = profile["elbow"]
	for index: int in range(2):
		Character.piece(legs[index], Vector3.DOWN*knee*0.49, Vector3(width*1.24,knee*1.05,width*1.26),"thigh",pants,Finish.LINEN)
		Character.piece(knees[index],Vector3(0,-shin*0.49,-0.01),Vector3(width*1.27,shin,width*1.75),"boot",LEATHER.darkened(0.18),Finish.LEATHER)
		Character.piece(arms[index],Vector3.DOWN*elbow*0.44,Vector3(width*1.19,elbow*1.09,width*1.20),"sleeve",sleeves,Finish.LINEN)
		Character.piece(elbows[index],Vector3.DOWN*elbow*0.38,Vector3(width*0.91,elbow*0.80,width*0.93),"vambrace",LEATHER,Finish.LEATHER)
		Details._ellipsoid(elbows[index], Vector3.DOWN * elbow * 0.83, Vector3(width * 0.74, width * 0.93, width * 0.78), SKIN)


static func _mech_legs(rig: Node3D, profile: Dictionary, metal: Color, loader: bool) -> void:
	var legs: Array = rig.get_meta("legs")
	var knees: Array = rig.get_meta("knees")
	var knee: float = profile["knee"]
	var shin: float = profile["hip"] - knee
	for index: int in range(2):
		var side := -1.0 if index == 0 else 1.0
		var knee_mount: Node3D = knees[index]
		_piston(legs[index], Vector3.DOWN * knee, 0.096 if loader else 0.118, metal)
		Details._frustum(knee_mount, Vector3(side * 0.066, -0.024, 0), 0.105, 0.105, 0.106, metal, 9).rotation.z = PI * 0.5
		if loader:
			_piston(knee_mount, Vector3(0, -shin + 0.059, 0.04), 0.080, metal)
			Details._box(knee_mount, Vector3(0, -shin + 0.056, -0.05), Vector3(0.243, 0.112, 0.324), DARK_IRON)
			for offset: float in [-0.056, 0.071]:
				Details._box(knee_mount, Vector3(0, -shin + 0.105, offset), Vector3(0.236, 0.052, 0.037), metal)
		else:
			var greave := Details._frustum(knee_mount, Vector3(0, -shin * 0.43, -0.023), 0.104, 0.141, shin * 0.91, metal, 6)
			greave.scale.z = 0.82
			Details._frustum(knee_mount, Vector3(0, -shin + 0.071, -0.06), 0.112, 0.149, 0.142, DARK_IRON, 6).scale.z = 1.30
			Details._box(knee_mount, Vector3(0, -shin + 0.133, -0.12), Vector3(0.142, 0.061, 0.14), metal)


static func _face(parent: Node3D, at: Vector3, size: Vector3) -> Node3D:
	var head := _mount(parent, at, "Head")
	Character.face(head,size,SKIN,false)
	for side: int in [-1,1]:
		Details._ellipsoid(head,Vector3(side*size.x*0.48,-0.004,0),Vector3(0.027,0.048,0.033),SKIN)
	return head


static func _hand(rig: Node3D, profile: Dictionary, index: int, name: String) -> Node3D:
	var elbows: Array = rig.get_meta("elbows")
	return _mount(elbows[index], Vector3.DOWN * float(profile["elbow"]) * 0.82, name)


static func _mount(parent: Node3D, at: Vector3, name: String) -> Node3D:
	var node := Node3D.new()
	node.name = name
	node.position = at
	parent.add_child(node)
	return node


static func _panel(parent: Node3D, at: Vector3, width: float, height: float, points: Array, tint: Color,
		thickness: float = 0.034) -> MeshInstance3D:
	var outline := PackedVector2Array()
	for point: Vector2 in points:
		outline.append(Vector2(point.x * width, point.y * height))
	var panel := Details._gear_plate(parent, outline, thickness, tint)
	panel.position = at
	panel.rotation.x = -PI * 0.5
	# These panels also represent leather and fabric, with a matte surface.
	var material := panel.material_override as StandardMaterial3D
	material.roughness = 0.78
	material.metallic = 0.20
	return panel


static func _piston(parent: Node3D, end: Vector3, width: float, tint: Color) -> void:
	var barrel := Details._frustum(parent,end*0.365,width*0.65,width*0.65,end.length()*0.73,DARK_IRON,14)
	barrel.quaternion = Quaternion(Vector3.UP,end.normalized())
	Surface.paint(barrel,Finish.IRON)
	var rod := Details._frustum(parent,end*0.81,width*0.31,width*0.31,end.length()*0.38,STEEL,14)
	rod.quaternion = barrel.quaternion
	Surface.paint(rod,Finish.IRON)
	for fraction: float in [0.09,0.60,0.70]:
		var collar := Details._frustum(parent,end*fraction,width*0.73,width*0.73,width*0.30,tint,12)
		collar.quaternion = barrel.quaternion
		Surface.paint(collar,Finish.IRON)
	Details._box(parent, end * 0.34, Vector3(width * 1.45, width * 1.08, width * 1.33), tint)


static func _mallet_handle(parent: Node3D, end: Vector3) -> void:
	Details._beam(parent, -end * 0.19, end, 0.054, WOOD)
	Details._beam(parent, -end * 0.16, end * 0.24, 0.062, LEATHER.darkened(0.29))


static func _blade(grip: Node3D, length: float, width: float, tint: Color) -> void:
	Details._beam(grip, Vector3(0, 0, 0.136), Vector3(0, 0, -0.09), 0.036, LEATHER)
	Details._box(grip, Vector3(0, 0, -0.082), Vector3(width * 1.55, 0.059, 0.048), BRASS)
	var edge := Details._gear_plate(grip, PackedVector2Array([Vector2(-width * 0.42, 0), Vector2(-width * 0.55, -length * 0.74),
		Vector2(0, -length), Vector2(width * 0.48, -length * 0.77), Vector2(width * 0.48, 0)]), width * 0.31, tint)
	edge.position.z = -0.105
	Details._beam(grip, Vector3(0, 0.015, -0.114), Vector3(0, 0.014, -length * 0.91), width * 0.19, STEEL)


static func _shield(parent: Node3D, width: float, height: float, team: Color, heavy: bool) -> void:
	var border := [Vector2(-0.5, 0.42), Vector2(0, 0.50), Vector2(0.5, 0.42), Vector2(0.43, -0.19),
		Vector2(0, -0.5), Vector2(-0.43, -0.19)]
	_panel(parent, Vector3.ZERO, width, height, border, STEEL if heavy else WOOD, 0.064)
	_panel(parent, Vector3(0, 0, -0.045), width * 0.83, height * 0.85, border, team.darkened(0.28), 0.032)
	Details._frustum(parent, Vector3(0, 0.104, -0.080), 0.041, 0.063, 0.050, BRASS, 6).rotation.x = -PI * 0.5
	if heavy:
		Details._beam(parent, Vector3(0, 0.046, -0.083), Vector3(0, -height * 0.365, -0.078), 0.05, STEEL)