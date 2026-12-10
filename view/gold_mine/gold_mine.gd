extends Node3D

const Conveyor := preload("res://view/gold_mine/conveyor.gd")
const ChimneySmoke := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const MODELS := [
	preload("res://view/gold_mine/tier_1/mine.gltf"),
	preload("res://view/gold_mine/tier_2/mine.gltf"),
	preload("res://view/gold_mine/tier_3/mine.gltf"),
	preload("res://view/gold_mine/tier_4/mine.gltf"),
	preload("res://view/gold_mine/tier_5/mine.gltf"),
	preload("res://view/gold_mine/tier_6/mine.gltf"),
]
const HEIGHTS := [0.5860, 0.6206, 0.5068, 0.5837, 0.6278, 0.6607]
var crane: MeshInstance3D
var conveyors: Array[Conveyor] = []
var cycle_seconds: float


static func height(level: int, width: float) -> float:
	return HEIGHTS[clampi(level, 1, MODELS.size()) - 1] * width


func assemble(level: int, width: float) -> void:
	var model: Node3D = MODELS[clampi(level, 1, MODELS.size()) - 1].instantiate()
	add_child(model)
	scale = Vector3.ONE * width
	if level < 3:
		return
	crane = model.get_node("Crane")
	cycle_seconds = 6.8 - 0.45 * (level - 3)
	if level >= 5:
		var ingots: Array[MeshInstance3D] = []
		for child in model.get_children():
			if child is MeshInstance3D and child.name.begins_with("Ingot"):
				ingots.append(child)
		if level == 6:
			_add_belt(Vector3(0.227, 0.159, 0.209), Vector3(0.244, 0.071, 0.410), ingots)
			for opening: Vector3 in [Vector3(0.224, 0.659, -0.126), Vector3(0.338, 0.636, -0.138)]:
				var plume := ChimneySmoke.instantiate() as GPUParticles3D
				plume.position = opening
				plume.scale = Vector3.ONE * 0.48
				model.add_child(plume, true)
		else:
			_add_belt(Vector3(0.137, 0.235, 0.133), Vector3(0.185, 0.088, 0.439), ingots)
	else:
		var mouth := Vector3(-0.031, 0.080, 0.085)
		if level == 4:
			mouth = Vector3(-0.105, 0.090, 0.070)
		_add_belt(mouth, mouth + Vector3(0.014, 0.0, 0.35), [])
	sample(0.0)


func _add_belt(start: Vector3, finish: Vector3, cargo: Array[MeshInstance3D]) -> void:
	var belt := Conveyor.new()
	add_child(belt)
	belt.assemble(start, finish, cargo)
	conveyors.append(belt)


func sample(seconds: float) -> void:
	if not crane:
		return
	var angle := TAU * seconds / cycle_seconds
	var swing := sin(angle)
	crane.rotation.y = lerpf(-0.38, 0.48, smoothstep(-0.76, 0.76, swing))
	# Hold the jib at each end while the winch lowers and retrieves the bucket.
	crane.set_blend_shape_value(0, smoothstep(0.67, 1.0, absf(swing)))
	for i in conveyors.size():
		conveyors[i].sample(seconds / (cycle_seconds * 0.61) + i * 0.37)
