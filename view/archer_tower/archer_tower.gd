extends RefCounted

const STAGES := [
	preload("res://view/archer_tower/tower_1.gltf"),
	preload("res://view/archer_tower/tower_2.gltf"),
	preload("res://view/archer_tower/tower_3.gltf"),
	preload("res://view/archer_tower/tower_4.gltf"),
	preload("res://view/archer_tower/tower_5.gltf"),
	preload("res://view/archer_tower/tower_6.gltf"),
]
# Model-space pivots measured from the ground, shared by targeting and selection.
const PIVOTS := [Vector3(-0.120, 0.962, 0.029), Vector3(0, 1.204, 0),
	Vector3(0, 1.332, 0), Vector3(0, 1.466, 0), Vector3(0, 1.611, 0), Vector3(0, 1.727, 0)]


static func height(level: int) -> float:
	# The hanging basket's hoist rises above the platform at tier three.
	return PIVOTS[level - 1].y + (0.20 if level == 3 else 0.12)


static func make(parent: Node3D, level: int) -> void:
	var tower: Node3D = STAGES[level - 1].instantiate()
	tower.name = "ArcherTowerT%d" % level
	parent.add_child(tower)
	var head: Node3D = tower.get_node("TowerWeapon")
	var bolt: Node3D = tower.get_node("LoadedBolt")
	bolt.reparent(head, false)
	head.position = PIVOTS[level - 1]
	head.rotation.y = PI - 0.32
	var origin := Marker3D.new()
	origin.name = "Muzzle"
	origin.position = Vector3(0, 0.058, -0.23 if level == 1 else -0.392)
	head.add_child(origin)
