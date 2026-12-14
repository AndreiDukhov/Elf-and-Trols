extends Node3D

# Every specialization at a given tier shares the same masonry.
const STAGES := [
	preload("res://view/element_tower/tower_1.gltf"),
	preload("res://view/element_tower/tower_2.gltf"),
	preload("res://view/element_tower/tower_3.gltf"),
	preload("res://view/element_tower/tower_4.gltf"),
	preload("res://view/element_tower/tower_5.gltf"),
	preload("res://view/element_tower/tower_6.gltf"),
]
const FOCI := [
	preload("res://view/element_tower/focus_1.gltf"),
	preload("res://view/element_tower/focus_2.gltf"),
	preload("res://view/element_tower/focus_3.gltf"),
	preload("res://view/element_tower/focus_4.gltf"),
	preload("res://view/element_tower/focus_5.gltf"),
	preload("res://view/element_tower/focus_6.gltf"),
]
const TINTS := {
	"frost": Vector3(0.028, 0.50, 1.0), "fire": Vector3(1.0, 0.18, 0.005),
	"arcane": Vector3(0.32, 0.03, 1.0), "poison": Vector3(0.39, 1.0, 0.006)
}
const ARCANE_HEIGHTS := [1.14, 1.30, 1.46, 1.61, 1.78, 1.96]
const POISON_HEIGHTS := [1.16, 1.28, 1.39, 1.50, 1.63, 1.76]
const ELIXIR := preload("res://view/element_tower/elixir.gdshader")
const ORBIT := preload("res://view/element_tower/orbit.gdshader")
const FROST_HEIGHTS := [1.13, 1.25, 1.36, 1.46, 1.60, 1.77]
const FIRE_HEIGHTS := [1.04, 1.20, 1.32, 1.45, 1.58, 2.05]
const FLAMES := preload("res://view/element_tower/flames.gdshader")
const MIST := preload("res://view/town_hall/fire/chimney_smoke.tscn")
const ENERGY := preload("res://view/element_tower/energy.gdshader")
const AURA := preload("res://view/element_tower/aura.gdshader")
const NOISE := preload("res://view/town_hall/fire/Textures/T_VFX_Noise_03.tga")
static var _finishes: Dictionary = {}
static var _aura_mesh: ArrayMesh
static var _mists: Dictionary = {}
static var _trail_mesh: TorusMesh
var _trail: MeshInstance3D
var _heart: Node3D
var _heart_y: float
var _meridian: Node3D
var _satellites: Node3D
static var _flame_mesh: BoxMesh
var _aura: MeshInstance3D
var _fire: MeshInstance3D
var _mount: Node3D
var _focus: Node3D
var _rings: Node3D
var _pulse_surfaces: Array[MeshInstance3D] = []
var _last_pulse := 0.0
var _rest_tilt: float


static func height(kind: String, level: int) -> float:
	match kind:
		"arcane": return ARCANE_HEIGHTS[level - 1]
		"poison": return POISON_HEIGHTS[level - 1]
		"frost": return FROST_HEIGHTS[level - 1]
	return FIRE_HEIGHTS[level - 1]


func assemble(kind: String, level: int) -> void:
	var model: Node3D = STAGES[level - 1].instantiate()
	model.name = "Tier%d" % level
	# Keep one shared Fort and only the active crown before entering the scene.
	if kind != "fire":
		model.get_node("Fire").free()
	if kind != "frost":
		model.get_node("Frost").free()
	var crown := model
	if kind in ["arcane", "poison"]:
		crown = FOCI[level - 1].instantiate()
		crown.get_node("Poison" if kind == "arcane" else "Arcane").free()
		model.add_child(crown)
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for index in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(index)
			if material is StandardMaterial3D and not material.vertex_color_use_as_albedo:
				material.vertex_color_use_as_albedo = true
			if material.resource_name in ["glow", "crystal", "glyph"]:
				part.set_surface_override_material(index, _finish(kind, material.resource_name))
				if not _pulse_surfaces.has(part):
					_pulse_surfaces.append(part)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	if kind == "frost" or kind == "poison":
		var frozen := kind == "frost"
		_mount = crown.get_node("Frost/IceMount" if frozen else "Poison/Still")
		_focus = _mount.get_node("IceFocus" if frozen else "Venom")
		_rest_tilt = 0.64 if frozen and level == 1 else 0.31
		_mount.rotation.y = PI - 0.52
		_focus.rotation.x = _rest_tilt
		_focus.get_node("MuzzleIce" if frozen else "Tip").add_child(muzzle)
		if frozen:
			_add_mist(_focus.get_node("Vapour"), level)
		else:
			for vent in _mount.find_children("Vent*", "Node3D", false, false):
				_add_mist(vent, level, true)
		var radius := 0.11 + 0.018 * level if frozen else 0.045 + 0.009 * level
		_add_aura(_focus, muzzle.get_parent_node_3d().position * (0.67 if frozen else 1.0), radius, kind)
	elif kind == "arcane":
		_heart = crown.get_node("Arcane/Heart")
		_heart_y = _heart.position.y
		_heart.add_child(muzzle)
		_add_aura(_heart, Vector3.ZERO, 0.105 + 0.025 * level, kind)
		_rings = crown.get_node_or_null("Arcane/Orbit")
		if _rings:
			_meridian = crown.get_node("Arcane/Meridian")
			_satellites = crown.get_node("Arcane/Satellites")
			if level == 6:
				_add_trail(_rings)
	else:
		model.get_node("Fire/MuzzleFire").add_child(muzzle)
		var bowl: Node3D = model.get_node("Fire/Flame")
		_add_fire(bowl, level)
		_rings = model.get_node_or_null("Fire/Orrery")
		_add_aura(bowl, Vector3.UP * (0.21 if _rings else 0.087), 0.155 + level * 0.025, kind)


static func _finish(kind: String, surface: String) -> ShaderMaterial:
	var key := surface + kind
	if not _finishes.has(key):
		var finish := ShaderMaterial.new()
		if surface == "aura":
			finish.shader = AURA
			finish.set_shader_parameter("tint", TINTS[kind])
			finish.set_shader_parameter("frozen", kind != "fire")
		else:
			if kind in ["arcane", "poison"]:
				finish.shader = ELIXIR
				finish.set_shader_parameter("poison", kind == "poison")
				finish.set_shader_parameter("glyph", surface == "glyph")
			else:
				finish.shader = ENERGY
				finish.set_shader_parameter("frozen", kind == "frost")
			finish.set_shader_parameter("faceted", surface == "crystal")
			finish.set_shader_parameter("noise_map", NOISE)
		_finishes[key] = finish
	return _finishes[key]


func _add_trail(socket: Node3D) -> void:
	if not _trail_mesh:
		_trail_mesh = TorusMesh.new()
		_trail_mesh.inner_radius = 0.447
		_trail_mesh.outer_radius = 0.483
		_trail_mesh.rings = 96
		_trail_mesh.ring_segments = 8
		var trail := ShaderMaterial.new()
		trail.shader = ORBIT
		_trail_mesh.material = trail
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.hide()
	socket.add_child(_trail)
	_pulse_surfaces.append(_trail)


func _add_fire(socket: Node3D, level: int) -> void:
	if not _flame_mesh:
		_flame_mesh = BoxMesh.new()
		var flame := ShaderMaterial.new()
		flame.shader = FLAMES
		flame.set_shader_parameter("noise_map", NOISE)
		_flame_mesh.material = flame
	_fire = MeshInstance3D.new()
	_fire.mesh = _flame_mesh
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var width := 0.57 if level == 6 else 0.39 + level*0.049
	var rise := 0.62 if level == 6 else 0.36 + level*0.057
	_fire.scale = Vector3(width, rise, width)
	_fire.position.y = rise*0.5 + (0.19 if level == 6 else -0.02)
	_fire.hide()
	socket.add_child(_fire)
	_pulse_surfaces.append(_fire)


func _add_mist(socket: Node3D, level: int, poison: bool = false) -> void:
	var plume := MIST.instantiate() as GPUParticles3D
	if not _mists.has(poison):
		var mist: ShaderMaterial = plume.draw_pass_1.material.duplicate()
		mist.set_shader_parameter("smoke_tint", Color("#a2e321" if poison else "#8bdcff"))
		_mists[poison] = mist
	plume.material_override = _mists[poison]
	plume.amount = 12 if poison else 10
	plume.rotation.x = 0.0 if poison else 0.76
	plume.scale = Vector3.ONE * (0.35 + 0.048 * level)
	socket.add_child(plume)


func _add_aura(socket: Node3D, offset: Vector3, radius: float, kind: String) -> void:
	if not _aura_mesh:
		# One billboard batch for the glow and all rising embers or flakes.
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 16:
			for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				batch.set_uv(uv)
				batch.set_uv2(Vector2(i, 0))
				batch.add_vertex(Vector3(uv.x*2-1, uv.y*2-1, 0))
		_aura_mesh = batch.commit()
	var glow := MeshInstance3D.new()
	glow.mesh = _aura_mesh
	glow.material_override = _finish(kind, "aura")
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.custom_aabb = AABB(Vector3(-2,-2,-2), Vector3(4,5,4))
	glow.position = offset
	glow.scale = Vector3.ONE * radius
	# Snapshots in fog never receive animation updates.
	glow.hide()
	socket.add_child(glow)
	_aura = glow
	_pulse_surfaces.append(glow)


func sample(target: Variant, phase: float, pulse: float) -> void:
	if _mount:
		var tilt := _rest_tilt
		if target is Vector3:
			var local := to_local(target) - _mount.position
			_mount.rotation.y = atan2(-local.x, -local.z)
			tilt = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.13, _rest_tilt)
		_focus.rotation.x = tilt + 0.10 * pulse
		_focus.position.z = 0.05 * pulse
	elif _heart:
		var t := phase * 0.05
		_heart.position.y = _heart_y + 0.019*sin(t*2.7) + 0.035*pulse
		_heart.rotation.y = t*0.83
		_heart.scale = Vector3.ONE * (1.0+0.12*pulse)
		if _rings:
			_rings.rotation = Vector3(0.17*cos(t), t*0.59, 0.36)
			_meridian.rotation = Vector3(0.0, -t*0.72, 0.16)
			_satellites.rotation.y = t*0.39
	elif _rings:
		_rings.rotation = Vector3(0.19 * sin(phase * 0.043), phase * 0.048, 0.28)
	if not _aura.visible:
		_aura.show()
		if _trail:
			_trail.show()
		if _fire:
			_fire.show()
	if not is_equal_approx(_last_pulse, pulse):
		for part in _pulse_surfaces:
			part.set_instance_shader_parameter("pulse", pulse)
		_last_pulse = pulse
