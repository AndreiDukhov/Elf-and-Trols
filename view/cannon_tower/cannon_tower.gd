extends RefCounted

const STAGES := [
	preload("res://view/cannon_tower/battery_1.gltf"),
	preload("res://view/cannon_tower/battery_2.gltf"),
	preload("res://view/cannon_tower/battery_3.gltf"),
	preload("res://view/cannon_tower/battery_4.gltf"),
	preload("res://view/cannon_tower/battery_5.gltf"),
	preload("res://view/cannon_tower/battery_6.gltf"),
]
const SMOKE := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const DECK := [0.619, 0.674, 0.730, 0.789, 0.853, 0.937]
const REST_ANGLE := 0.21


static func height(level: int) -> float:
	return DECK[level - 1] + 0.49 + level * 0.015


static func make(parent: Node3D, level: int) -> void:
	var model: Node3D = STAGES[level - 1].instantiate()
	model.name = "CannonTowerT%d" % level
	parent.add_child(model)
	var head: Node3D = model.get_node("TowerWeapon")
	var slide: Node3D = model.get_node("RecoilSlide")
	slide.reparent(head, false)
	head.position.y = DECK[level - 1] + 0.288
	head.rotation.y = PI - 0.24
	slide.rotation.x = REST_ANGLE
	var origin := Marker3D.new()
	origin.name = "Muzzle"
	origin.position.z = -(0.439 + 0.038 * level)
	slide.add_child(origin)
	if level >= 4:
		for i in (2 if level == 6 else 1):
			var plume := SMOKE.instantiate() as GPUParticles3D
			plume.position = Vector3(-0.182 + 0.364*i, 0.116 + 0.045*(level-4) - 0.066*i, 0.236)
			plume.scale = Vector3.ONE * 0.39
			head.add_child(plume, true)
