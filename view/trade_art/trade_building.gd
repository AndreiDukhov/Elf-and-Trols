extends Node3D

const QUARRIES := [
	preload("res://view/trade_art/quarry_1.gltf"),
	preload("res://view/trade_art/quarry_2.gltf"),
	preload("res://view/trade_art/quarry_3.gltf"),
	preload("res://view/trade_art/quarry_4.gltf"),
	preload("res://view/trade_art/quarry_5.gltf"),
	preload("res://view/trade_art/quarry_6.gltf"),
]
const LODGES := [
	preload("res://view/trade_art/lodge_1.gltf"),
	preload("res://view/trade_art/lodge_2.gltf"),
	preload("res://view/trade_art/lodge_3.gltf"),
	preload("res://view/trade_art/lodge_4.gltf"),
	preload("res://view/trade_art/lodge_5.gltf"),
]
const NOISE := preload("res://view/town_hall/fire/Textures/T_VFX_Noise_03.tga")
const ELIXIR := preload("res://view/element_tower/elixir.gdshader")
const FLAMES := preload("res://view/element_tower/flames.gdshader")
const SHOP_SCALE := 1.48
static var _finishes: Dictionary = {}
static var _fire_mesh: BoxMesh
var _cart: Node3D
var _cable: Node3D
var _bucket: Node3D
var _cog: Node3D
var _crown: Node3D
var _core: Node3D
var _core_y: float


static func height(kind: String, level: int, width: float) -> float:
	if kind == "shop":
		return SHOP_SCALE * width * [0.704, 0.991, 1.051, 1.063, 1.257][level - 1]
	return width * [0.681, 0.755, 0.829, 0.903, 0.977, 1.314][level - 1]


func assemble(kind: String, level: int, width: float, shop: String) -> void:
	var is_shop := kind == "shop"
	var stage: PackedScene = LODGES[level - 1] if is_shop else QUARRIES[level - 1]
	var model: Node3D = stage.instantiate()
	model.name = "Tier%d" % level
	scale = Vector3.ONE * width * (SHOP_SCALE if is_shop else 1.0)
	if is_shop:
		for key: String in ["attack", "survival", "speed"]:
			if key != shop:
				model.get_node(key.capitalize()).free()
	else:
		_cart = model.get_node("Cart")
		_cable = model.get_node_or_null("Cable")
		_bucket = model.get_node_or_null("Bucket")
		_cog = model.get_node_or_null("Cog")
		_crown = model.get_node_or_null("Crown")
		_core = model.get_node_or_null("Core")
		if _core:
			_core_y = _core.position.y
		sample(0.0)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", false, false):
		for index in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(index) as StandardMaterial3D
			if not material:
				continue
			if not material.vertex_color_use_as_albedo:
				material.vertex_color_use_as_albedo = true
			match material.resource_name:
				"glow", "crystal":
					part.set_surface_override_material(index, _finish(material.resource_name))
				"ember":
					material.emission_enabled = true
					material.emission = Color("#ff8a14")
					material.emission_energy_multiplier = 1.4
	for socket in model.find_children("Flame*", "Node3D", false, false):
		_add_fire(socket)
	add_child(model)


static func _finish(key: String) -> ShaderMaterial:
	if not _finishes.has(key):
		var finish := ShaderMaterial.new()
		finish.shader = FLAMES if key == "flame" else ELIXIR
		finish.set_shader_parameter("noise_map", NOISE)
		if key != "flame":
			finish.set_shader_parameter("faceted", key == "crystal")
		_finishes[key] = finish
	return _finishes[key]


static func _add_fire(socket: Node3D) -> void:
	if not _fire_mesh:
		_fire_mesh = BoxMesh.new()
		_fire_mesh.material = _finish("flame")
	var fire := MeshInstance3D.new()
	fire.mesh = _fire_mesh
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.scale = Vector3(0.21, 0.29, 0.21)
	fire.position.y = fire.scale.y * 0.5 - 0.012
	socket.add_child(fire)


func sample(seconds: float) -> void:
	if not _cart:
		return
	var phase := seconds * TAU / 6.0
	_cart.position.z = 0.212 + 0.18 * cos(phase)
	if _cable:
		var length := 0.15 + 0.048 * sin(phase * 2.0)
		_cable.scale.y = length
		_bucket.position.y = _cable.position.y - length
	elif _cog:
		_cog.rotation.z = phase + 0.38 * sin(phase * 2.0)
	elif _core:
		_crown.rotation.y = -phase
		_core.rotation.y = phase
		_core.position.y = _core_y + 0.022 * sin(phase * 2.0)
