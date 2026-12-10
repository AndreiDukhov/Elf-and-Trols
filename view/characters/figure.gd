extends RefCounted

const HUMAN := preload("res://view/characters/human.glb")
const TROLL := preload("res://view/characters/troll.glb")
const Appearance := preload("res://data/elf_appearance.gd")
const MAPS := {
	"Skin": preload("res://view/characters/skin.jpg"), "Hide": preload("res://view/characters/troll_hide.jpg"),
	"Tunic": preload("res://view/characters/tunic.jpg"), "Boots": preload("res://view/characters/boots.jpg"),
	"Baldric": preload("res://view/art/leather.jpg"), "Apron": preload("res://view/art/leather.jpg"),
	"WarBelt": preload("res://view/art/leather.jpg"), "Wrap": preload("res://view/art/linen.jpg"),
	"Lappets": preload("res://view/art/leather.jpg"), "Cuff": preload("res://view/art/leather.jpg"),
	"Bindings": preload("res://view/art/iron.jpg"), "Harness": preload("res://view/art/leather.jpg"), "Beard": preload("res://view/art/hair.jpg"),
	"Trousers": preload("res://view/characters/trousers.jpg"), "Eyes": preload("res://view/characters/eyes.png"),
	"Short": preload("res://view/characters/short.png"), "Long": preload("res://view/characters/long.png"),
	"Tail": preload("res://view/characters/tail.png"), "Brows": preload("res://view/characters/brows.png")
}
const RELIEF := preload("res://view/characters/skin_relief.png")
const HAIR := ["Long", "Tail", "Short"]


static func mount(rig: Node3D, troll: bool, look: Dictionary) -> Dictionary:
	var actor: Node3D = (TROLL if troll else HUMAN).instantiate()
	rig.add_child(actor)
	var skeleton := actor.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var drivers: Array[Node3D] = []
	var by_name := {}
	for index in range(skeleton.get_bone_count()):
		var bone := Node3D.new()
		bone.name = skeleton.get_bone_name(index)
		var parent_index := skeleton.get_bone_parent(index)
		var parent := drivers[parent_index] if parent_index >= 0 else rig
		parent.add_child(bone)
		bone.transform = skeleton.get_bone_rest(index)
		drivers.append(bone)
		by_name[bone.name] = bone
	rig.set_meta("skeleton", skeleton)
	rig.set_meta("pose_drivers", drivers)
	for node: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		var slot: String = node.mesh.surface_get_material(0).resource_name
		if slot == "Armor":
			node.hide()
			rig.set_meta("armor_shell", node)
			continue
		if slot in HAIR:
			node.visible = slot == ("Tail" if troll else HAIR[int(look["hair"])])
		var material := StandardMaterial3D.new()
		material.albedo_texture = MAPS.get("Hide" if troll and slot == "Skin" else slot)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.roughness = 0.88
		if slot == "Skin":
			material.normal_enabled = true
			material.normal_texture = RELIEF
			material.normal_scale = 0.53 if troll else 0.32
			material.roughness = 0.71
			if not troll:
				material.albedo_color = [Color.WHITE, Color("#fff5f1"), Color("#c59b7e"), Color("#bcb293"), Color("#8f766c")][look["skin"]]
		elif slot == "Ivory":
			material.albedo_color = Color("#d8c398")
			material.roughness = 0.47
		elif slot == "Hardware" or slot == "Ferrules":
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.albedo_color = Color("#aa8753")
			material.metallic = 0.66
			material.roughness = 0.35
		elif slot == "Beard":
			material.albedo_color = Color("#737067")
		elif slot in ["Baldric","Apron","Harness","WarBelt","Wrap","Lappets","Cuff","Bindings"]:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.albedo_color = Color("#b99873") if slot == "Harness" else Color.WHITE
			if slot == "Wrap":
				material.albedo_color = Color("#664b3e")
			elif slot == "Lappets":
				material.albedo_color = Color("#947758")
			elif slot == "Bindings":
				material.metallic = 0.53
				material.albedo_color = Color("#d0b38b")
			if slot == "Apron":
				node.visible = look["outfit"] == 1
			if slot in ["Baldric","Apron","Harness","Lappets"]:
				var leather := ShaderMaterial.new()
				leather.shader = preload("res://view/characters/sewn_leather.gdshader")
				leather.set_shader_parameter("hide_map", MAPS["Baldric"])
				leather.set_shader_parameter("relief", preload("res://view/art/leather_normal.png"))
				leather.set_shader_parameter("dye", material.albedo_color)
				node.material_override = leather
				continue
		elif slot in HAIR or slot == "Brows":
			var dye := Appearance.color("hair_color", look.get("hair_color", 0))
			material.albedo_color = Color("#594f43") if troll else dye.lightened(0.13)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.28
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif slot == "Tunic":
			material.albedo_color = Color("#917b63") if troll else Appearance.color("cloth",look["cloth"]).lightened(0.35)
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif slot == "Eyes":
			var eyes := ShaderMaterial.new()
			eyes.shader = preload("res://view/characters/iris.gdshader")
			eyes.set_shader_parameter("eye_map", MAPS["Eyes"])
			eyes.set_shader_parameter("iris_color", Color("#e3a34b") if troll else Appearance.color("eyes",look["eyes"]))
			eyes.set_shader_parameter("eyeshine", 0.16 if troll else 0.0)
			node.material_override = eyes
			continue
		node.material_override = material
	return by_name


static func apply_pose(rig: Node3D) -> void:
	if not rig.has_meta("skeleton"):
		return
	var skeleton: Skeleton3D = rig.get_meta("skeleton")
	var drivers: Array = rig.get_meta("pose_drivers")
	for index in range(drivers.size()):
		var bone: Node3D = drivers[index]
		skeleton.set_bone_pose_rotation(index, bone.quaternion)
	var torso: Node3D = rig.get_meta("torso")
	skeleton.set_bone_pose_position(skeleton.find_bone("Torso"),torso.position)
