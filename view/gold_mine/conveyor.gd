extends Node3D

const CLEATS := 12
var length: float
var width: float
var cleats: MultiMesh
var loads: Array[MeshInstance3D] = []
var load_sizes: Array[Vector3] = []
static var steel: StandardMaterial3D
static var rubber: StandardMaterial3D
static var gold: StandardMaterial3D


func assemble(start: Vector3, finish: Vector3, supplied: Array[MeshInstance3D]) -> void:
	if not steel:
		steel = _finish(Color("#756958"), 0.55)
		rubber = _finish(Color("#3a3530"), 0.05)
		gold = _finish(Color("#db9f39"), 0.60)
	position = start
	basis = Basis.looking_at(finish - start, Vector3.UP, true)
	length = start.distance_to(finish)
	width = 0.087 if not supplied.is_empty() else 0.097
	if supplied.is_empty():
		_box(Vector3(0, -0.010, length * 0.5), Vector3(width, 0.020, length), rubber)
		for side: int in [-1, 1]:
			var x := side * (width * 0.5 + 0.005)
			_box(Vector3(x, -0.012, length * 0.5), Vector3(0.010, 0.029, length + 0.016), steel)
			for fraction: float in [0.24, 0.89]:
				var leg_height := start.y - 0.024
				_box(Vector3(x, -0.02 - leg_height * 0.5, length * fraction), Vector3(0.014, leg_height, 0.017), steel)
		for z: float in [0.0, length]:
			var drum := CylinderMesh.new()
			drum.radial_segments = 12
			drum.rings = 0
			drum.top_radius = 0.013
			drum.bottom_radius = 0.013
			drum.height = width + 0.015
			drum.material = steel
			var roller := MeshInstance3D.new()
			roller.mesh = drum
			roller.position = Vector3(0, -0.010, z)
			roller.rotation.z = PI / 2.0
			add_child(roller)
		var nugget := SphereMesh.new()
		nugget.radial_segments = 6
		nugget.rings = 2
		nugget.material = gold
		for i in range(4):
			var ore := MeshInstance3D.new()
			ore.mesh = nugget
			ore.rotation.y = i * 1.7
			ore.scale = Vector3(0.041 + i * 0.003, 0.028, 0.037)
			add_child(ore)
			loads.append(ore)
	else:
		for ingot in supplied:
			# Imported ingot vertices already follow the slope in model space.
			var orientation := basis.inverse() * ingot.basis
			ingot.reparent(self, false)
			ingot.basis = orientation
			loads.append(ingot)
	for ore in loads:
		load_sizes.append(ore.scale)
	var rib := BoxMesh.new()
	rib.size = Vector3(width * 0.93, 0.004, 0.006)
	rib.material = steel
	cleats = MultiMesh.new()
	cleats.transform_format = MultiMesh.TRANSFORM_3D
	cleats.mesh = rib
	cleats.instance_count = CLEATS
	var strip := MultiMeshInstance3D.new()
	strip.multimesh = cleats
	add_child(strip)


func sample(turns: float) -> void:
	for i in CLEATS:
		var z := fposmod(turns + float(i) / CLEATS, 1.0) * length
		cleats.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 0.001, z)))
	for i in loads.size():
		var phase := fposmod(turns + float(i) / loads.size(), 1.0)
		var emergence := smoothstep(0.0, 0.055, phase) * (1.0 - smoothstep(0.93, 1.0, phase))
		loads[i].scale = load_sizes[i] * maxf(0.001, emergence)
		loads[i].position = Vector3(0, 0.015 - 0.045 * smoothstep(0.93, 1.0, phase), phase * length)


static func _finish(color: Color, metal: float) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = metal
	finish.roughness = 0.72
	return finish


func _box(center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	add_child(part)
