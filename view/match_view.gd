extends Node3D

const MatchState = preload("res://simulation/match_state.gd")
const TerrainView = preload("res://view/terrain_view.gd")
const SceneDetails = preload("res://view/scene_details.gd")
const SuppliedActor := preload("res://view/characters/supplied_actor.gd")
const CrewModels := preload("res://view/crew_models.gd")
const ForestModels = preload("res://view/forest_models.gd")
const Minimap = preload("res://view/minimap.gd")
const HunterStatusFx := preload("res://view/hunter_status_fx.gd")
const HunterHud = preload("res://view/hunter_hud.gd")
const HunterTrade = preload("res://view/hunter_trade.gd")
const RtsIcon = preload("res://view/rts_icon.gd")
const BuildingQueue = preload("res://view/building_queue.gd")
const TacticsPanel = preload("res://view/tactics_panel.gd")
const WorldHealth = preload("res://view/world_health.gd")
const MatchSounds = preload("res://view/match_sounds.gd")
const Unit = preload("res://simulation/unit_state.gd")
const RtsCamera = preload("res://view/rts_camera.gd")
const SettingsPanel = preload("res://view/settings_panel.gd")
const StoneSkin = preload("res://view/stone_skin.gd")
const PlayerColors := preload("res://data/player_colors.gd")
const ElfAppearance := preload("res://data/elf_appearance.gd")
const HunterImpact := preload("res://view/hunter_impact.gd")
const TowerProjectile := preload("res://view/tower_projectile.gd")
const Footprints := preload("res://view/footprints.gd")
const IMPACT_HEARING_RADIUS := 16.0
@onready var preferences: Node = get_node("/root/PlayerSettings")
@onready var lan: Node = get_node("/root/LanSession")
var settings: SettingsPanel
var building_queue := BuildingQueue.new()

@onready var camera: RtsCamera = $Camera3D
@onready var menu_button: Button = $HUD/MenuButton
@onready var match_menu: ColorRect = $HUD/MatchMenu
@onready var menu_content: VBoxContainer = $HUD/MatchMenu/Center/Card/Content
@onready var info: Label = $HUD/Selection/Row/Details/Info
@onready var selection_stats: Label = $HUD/Selection/Row/Details/Stats
@onready var portrait: RtsIcon = $HUD/Selection/Row/Portrait
@onready var vitals: Control = $HUD/Selection/Row/Details/Vitals
@onready var health_row: Control = $HUD/Selection/Row/Details/Health
@onready var health_bar: ProgressBar = $HUD/Selection/Row/Details/Health/Bar
@onready var health_value: Label = $HUD/Selection/Row/Details/Health/Value
@onready var hunter_hud: HunterHud = $HUD/HunterHud
@onready var selection_card: PanelContainer = $HUD/Selection
@onready var trade: HunterTrade = $HUD/Trade
@onready var minimap: Minimap = $HUD/Minimap
@onready var tactics: TacticsPanel = $HUD/Tactics

@export var bot_count: int = 0
@export var map_seed: int = 0
@export var map_id: String = "small"
@export var online_match: bool = false
var solo_test_mode := false
@export var extra_humans: int = 0
var elf_colors: Dictionary = {}
var elf_looks: Dictionary = {}
var footprints: Footprints
@export_enum("Человек:1", "Тролль:2") var starting_player: int = 1

var terrain_view: TerrainView
var construction_markers: Dictionary = {}
var remembered_bodies: Dictionary = {}
var income_popups: Dictionary = {}
var damage_popups: Dictionary = {}
var ui_sounds: MatchSounds
var combat_sounds: MatchSounds
var last_tower_audio_tick: int = -1
var last_combat_audio_id: int = 0
var last_hunter_level: int = 1
var tree_mesh := BoxMesh.new()

var shop_mesh := BoxMesh.new()
var simulation: MatchState
var bodies: Dictionary = {}
var active_player: int = 1
var selected_player: int = 1
var building_bodies: Dictionary = {}
var worker_bodies: Dictionary = {}
var fading_trees: Dictionary = {}
var covered_trees: Dictionary = {}
var tree_scan_remaining := 0.0
var stump_bodies: Dictionary = {}
var build_action: String = ""
var build_turns: int = 0
var last_shop_arrival: int = -1
var ghost_facing: MeshInstance3D
var aimed_ability: String = ""
var aimed_order: String = ""
var extra_meshes: Dictionary = {}
var last_hunt_started: bool = false
var effect_nodes: Dictionary = {}
var ping_markers: Dictionary = {}
var played_effect_id: int = 0
var ghost: MeshInstance3D
var ghost_material: StandardMaterial3D
var wall_mesh := BoxMesh.new()
var gate_mesh := BoxMesh.new()
var tower_mesh := BoxMesh.new()
var camp_mesh := BoxMesh.new()
var attack_mesh := ImmediateMesh.new()
var upgrade_button: Button
var gate_button: Button
var selected_building: StaticBody3D
var selected_engineer: int = 0
var selected_squad := PackedInt32Array()
var squad_rings: Dictionary = {}
var selection_box: Panel
var selection_start := Vector2.ZERO
var selecting: bool = false
var selection_additive: bool = false
var selection_baseline := PackedInt32Array()
var selection_had_main: bool = false
var spectator: bool = false
var tower_hint: PanelContainer
var tower_hint_text: Label
var _next_hover_check: int = 0
var accumulator: float = 0.0
var grid_view: MeshInstance3D
var route_view: MeshInstance3D
var rally_flag: Node3D
@onready var elf_bag_row: PanelContainer = $HUD/BuilderBag
var elf_bag_icons: Array[RtsIcon] = []
var last_impact_id: int = 0
var last_tower_shot_id := 0
var tower_effects: Node3D
var ring: MeshInstance3D
var route_mesh := ImmediateMesh.new()
var faction_dock := preload("res://view/faction_dock.gd").new()


func _ready() -> void:
	if online_match:
		lan.closed.connect(_network_closed)
		if not lan.online:
			_network_closed(lan.match_error)
			return
	for control: Control in $HUD.get_children():
		control.theme = StoneSkin.theme()
	$HUD/Dock.add_theme_stylebox_override("panel", StoneSkin.panel(0, true))
	for card: Control in [selection_card, hunter_hud, tactics, $HUD/Result]:
		card.add_theme_stylebox_override("panel", StoneSkin.panel(12))
	StoneSkin.title(info)
	$HUD/Selection/Row/Details.add_child(building_queue)
	_make_elf_bag()
	_create_tower_hint()
	selection_box = Panel.new()
	selection_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.91, 0.81, 0.44, 0.10)
	box_style.border_color = Color("#ead389")
	box_style.set_border_width_all(1)
	selection_box.add_theme_stylebox_override("panel", box_style)
	$HUD.add_child(selection_box)
	selection_box.hide()
	ui_sounds = MatchSounds.new()
	combat_sounds = MatchSounds.new()
	add_child(ui_sounds)
	add_child(combat_sounds)
	active_player = lan.local_player() if online_match else starting_player
	selected_player = active_player
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prototype.json"))
	simulation = MatchState.new(data, bot_count, map_seed, map_id, extra_humans, solo_test_mode)
	elf_colors = PlayerColors.assign(simulation.units.keys(), elf_colors)
	if not online_match and not elf_looks.has(1):
		elf_looks[1] = preferences.elf_appearance
	footprints = Footprints.new()
	add_child(footprints)
	footprints.configure(simulation)
	var local_unit: Unit = simulation.units[active_player]
	camera.configure(float(simulation.size), local_unit.position + Vector2(6, -1))
	settings = SettingsPanel.new()
	$HUD.add_child(settings)
	settings.z_index = 9
	StoneSkin.title(menu_button)
	StoneSkin.title(menu_content.get_node("Title"))
	var plate := StoneSkin.panel(8)
	menu_button.add_theme_stylebox_override("normal", plate)
	var hover := plate.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.20, 1.14, 1.02)
	menu_button.add_theme_stylebox_override("hover", hover)
	menu_button.pressed.connect(_open_match_menu)
	menu_content.get_node("Return").pressed.connect(_close_match_menu)
	menu_content.get_node("Settings").pressed.connect(_open_settings)
	menu_content.get_node("Leave").pressed.connect(_return_to_menu)
	settings.dismissed.connect(func() -> void: menu_content.get_node("Settings").grab_focus())
	preferences.changed.connect(_apply_settings)
	_apply_settings()
	_make_board()
	portrait.framed = true
	_make_construction()
	trade.configure(simulation)
	trade.artifact_drag_started.connect(ui_sounds.play_effect.bind("artifact_drag"))
	hunter_hud.configure(simulation, $HUD/Selection/Row/Details/StatIcons)
	hunter_hud.cast_requested.connect(func(key: String) -> void: _begin_ability(key, preferences.binding_held("queue")))
	hunter_hud.action_requested.connect(_elf_panel_action)
	upgrade_button = hunter_hud.building_actions["upgrade"]
	gate_button = hunter_hud.building_actions["gate"]
	$HUD/Selection/Row/Details/Health/Heart.show_mark("stat:health")
	$HUD/Selection/Row/Details/Vitals/ManaIcon.show_mark("stat:mana")
	trade.sender = _send_hunter_command
	minimap.configure(simulation, camera, elf_colors)
	minimap.confirm_point = _confirm_minimap_point
	$HUD/FocusElf/Portrait.show_mark("elf")
	$HUD/FocusElf.pressed.connect(_focus_own_unit)
	tactics.configure(simulation)
	tactics.action.connect(_use_tactic)
	trade.notice.connect(_trade_notice)
	_make_outpost()
	$HUD/Result/Content/Menu.pressed.connect(_return_to_menu)
	_make_units()
	_make_indicators()
	faction_dock.configure(self)
	get_viewport().size_changed.connect(faction_dock.fit)
	_refresh_view(0.0)
	if online_match:
		var presets: Dictionary = data["map"]["presets"]
		var preset: Dictionary = presets.get(map_id, presets["small"])
		lan.match_started.connect(_network_started.bind(preset["name"]))
		lan.command_rejected.connect(_network_rejected)
		$HUD/Status.text = "Ждём загрузки карты у всех игроков…"
		lan.attach(simulation)


func _process(delta: float) -> void:
	if simulation == null:
		return
	if match_menu.visible and not online_match:
		return
	if not match_menu.visible:
		_refresh_tower_hint()
	if online_match:
		_refresh_view(get_node("/root/LanSession").visual_alpha())
		_update_ghost()
		return
	var interval := 1.0 / float(simulation.ticks_per_second)
	accumulator += delta
	while accumulator >= interval:
		simulation.step()
		accumulator -= interval
	_refresh_view(accumulator / interval)
	_update_ghost()


func _input(event: InputEvent) -> void:
	if settings.visible:
		return
	if preferences.binding_pressed("cancel", event):
		if match_menu.visible:
			_close_match_menu()
		else:
			_open_match_menu()
		get_viewport().set_input_as_handled()
		return
	if match_menu.visible:
		return
	if selecting and event is InputEventMouseMotion:
		_show_selection_box(event.position)
	elif selecting and preferences.binding_matches("select", event) and not event.is_pressed():
		_finish_selection(_pointer_position(event))
		get_viewport().set_input_as_handled()
	if not build_action.is_empty() and preferences.binding_pressed("order", event):
		_cancel_build()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if match_menu.visible or settings.visible or (online_match and lan.loading) or not event.is_pressed() or event.is_echo():
		return
	if preferences.binding_pressed("settings", event):
		_open_settings()
		return
	if not simulation.winner.is_empty():
		return
	if _hunter_blind() and not preferences.binding_pressed("test_role", event):
		return
	var queued: bool = preferences.binding_held("queue", event)
	if not build_action.is_empty() and preferences.binding_pressed("rotate", event):
		build_turns = (build_turns + 1) % 4
		_update_ghost()
		return
	var ability := _hotkey_ability(event)
	if not ability.is_empty() and (selected_squad.is_empty() or selected_player == active_player):
		_begin_ability(ability, queued)
		return
	if preferences.binding_pressed("select", event):
		_select_at(_pointer_position(event), queued, event is InputEventMouseButton and event.double_click)
		return
	if preferences.binding_pressed("order", event):
		_order_at(_pointer_position(event), queued)
		return
	if preferences.binding_pressed("ping", event):
		_begin_order("ping")
		return
	_run_shortcut(event)


func _run_shortcut(event: InputEvent) -> void:
	for action: String in preferences.bindings:
		if not preferences.binding_matches(action, event):
			continue
		match action:
			"attack_move", "move_order", "stop_order":
				_begin_combat_order(action)
			"menu_top":
				_open_tactics("build" if active_player != 2 else "skills")
			"menu_secondary":
				_open_tactics("skills" if active_player != 2 else "stats")
			"grid":
				_toggle_grid()
			"wall":
				_begin_build("place_wall")
			"demolish":
				_begin_build("remove_wall")
			"upgrade":
				_upgrade_selected()
			"tower":
				_begin_build("build_tower")
			"hall":
				_begin_build("build_camp")
			"gate":
				_begin_build("build_gate")
			"toggle_gate":
				_toggle_selected_gate()
			"focus":
				_focus_own_unit()
			"repair":
				if active_player != 2 and not spectator:
					_begin_order("repair")
			"clear_queue":
				_clear_selected_queue()
			"building_menu":
				_open_selected_building_menu()
			"call_champion":
				if selected_building != null and hunter_hud.building_actions["champion_menu"].visible:
					_elf_panel_action("champion_menu")
			"sell_item":
				if active_player == 2:
					var slot := trade.bag_slots.find(get_viewport().gui_get_hovered_control())
					if slot >= 0:
						trade._sell(slot)
			"dismiss":
				_dismiss_selection()
			"test_role":
				_switch_local_role()
			_:
				if action.begins_with("item_"):
					_send_command({"type": "use_item", "slot": int(action.trim_prefix("item_"))})
				elif action.begins_with("construct_"):
					_begin_build("build:" + action.trim_prefix("construct_"))


func _pointer_position(event: InputEvent) -> Vector2:
	return event.position if event is InputEventMouseButton else get_viewport().get_mouse_position()


func _select_at(screen: Vector2, queued: bool, double_click: bool) -> void:
	if not aimed_ability.is_empty() or not aimed_order.is_empty():
		_target_tactic(screen, queued)
		return
	if not build_action.is_empty():
		_confirm_build(screen, queued)
		return
	selecting = not double_click
	selection_start = screen
	selection_additive = queued
	selection_baseline = selected_squad.duplicate()
	selection_had_main = selected_player == active_player
	_pick(screen, double_click)
	if queued and selected_building == null:
		for id: int in selection_baseline:
			if not selected_squad.has(id):
				selected_squad.append(id)
		if selection_had_main:
			selected_player = active_player


func _order_at(screen: Vector2, queued: bool) -> void:
	if not aimed_ability.is_empty() or not aimed_order.is_empty():
		aimed_ability = ""
		aimed_order = ""
		$HUD/Status.text = ""
		return
	if not build_action.is_empty():
		_cancel_build()
		return
	if selected_building != null:
		var cell: Vector2i = selected_building.get_meta("anchor")
		var building := simulation.building_at(cell)
		if building.get("owner") == active_player and simulation.supports_rally(building):
			var point: Variant = terrain_view.ray_point(camera, screen)
			if point is Vector3 and _send_command({"type": "set_rally", "cell": cell, "target": Vector2(point.x, point.z)}):
				$HUD/Status.text = "Точка сбора назначена"
			return
	if not selected_squad.is_empty():
		_order_group(screen, queued)
	elif selected_engineer != 0:
		_issue_engineer_order(screen)
	if selected_player == active_player:
		_issue_order(screen, queued)


func _dismiss_selection() -> void:
	if selected_building != null:
		var cell: Vector2i = selected_building.get_meta("anchor")
		if simulation.building_at(cell).get("owner") == active_player:
			_send_command({"type": "demolish_building", "cell": cell})
		return
	if not selected_squad.is_empty():
		var batch := MatchState.Warband.GROUP_LIMIT
		for start: int in range(0, selected_squad.size(), batch):
			_send_command({"type": "group_order", "members": selected_squad.slice(start, start + batch), "intent": "dismiss"})
	elif selected_engineer != 0 and _send_command({"type": "dismiss_engineer", "engineer": selected_engineer}):
		selected_engineer = 0
		selected_player = active_player


func _switch_local_role() -> void:
	if online_match:
		return
	_cancel_build()
	active_player = 3 - active_player
	tree_scan_remaining = 0.0
	for effect: Node in tower_effects.get_children():
		effect.queue_free()
	selected_squad.clear()
	selected_engineer = 0
	trade.close_shop()
	tactics.close_panel()
	aimed_order = ""
	aimed_ability = ""
	var unit: Unit = simulation.units[active_player]
	selected_player = active_player if unit.health > 0.0 else 0
	$HUD/Status.text = ""
	selected_building = null
	camera.set_focus(unit.position)


func _show_selection_box(end: Vector2) -> void:
	var bounds := Rect2(selection_start, end - selection_start).abs()
	selection_box.position = bounds.position
	selection_box.size = bounds.size
	selection_box.visible = bounds.size.length() >= 7.0


func _finish_selection(end: Vector2) -> void:
	selecting = false
	selection_box.hide()
	var bounds := Rect2(selection_start, end - selection_start).abs()
	if bounds.size.length() < 7.0:
		return
	_select_group(bounds, selection_additive)


func _select_group(bounds: Rect2, additive: bool = false) -> void:
	selected_squad = selection_baseline.duplicate() if additive else PackedInt32Array()
	selected_player = active_player if additive and selection_had_main else 0
	selected_engineer = 0
	selected_building = null
	tactics.close_panel()
	var own_body: StaticBody3D = bodies.get(active_player)
	if own_body != null and _inside_selection(bounds, own_body):
		selected_player = active_player
	for id: int in worker_bodies:
		if _can_select_crew(id) and not selected_squad.has(id) and _inside_selection(bounds, worker_bodies[id]):
			selected_squad.append(id)


func _inside_selection(bounds: Rect2, body: StaticBody3D) -> bool:
	var center := body.global_position + Vector3.UP * 0.45
	return body.visible and not camera.is_position_behind(center) and bounds.has_point(camera.unproject_position(center))


func _order_group(screen: Vector2, queued: bool = false) -> void:
	var members := PackedInt32Array()
	for id: int in selected_squad:
		if not simulation.forestry.workers.has(id):
			members.append(id)
	if members.is_empty():
		return
	var body := _body_at(screen)
	var command := {"type": "group_order", "members": members, "intent": "attack"}
	if body != null:
		if body.has_meta("anchor"):
			var cell: Vector2i = body.get_meta("anchor")
			var building := simulation.building_at(cell)
			var owner := int(building.get("owner", 0))
			if owner > 0 and ((owner == 2) != (active_player == 2) or (active_player != 2 and float(building["health"]) < simulation.building_max_health(building))):
				command["cell"] = cell
		elif body.has_meta("worker_id"):
			var id := int(body.get_meta("worker_id"))
			var owner := int(simulation.crew_member(id).get("owner", 0))
			if owner > 0 and (owner == 2) != (active_player == 2):
				command["target_worker"] = id
		elif body.has_meta("player_id"):
			var player := int(body.get_meta("player_id"))
			if (player == 2) != (active_player == 2):
				command["target_player"] = player
	if command.size() == 3:
		var point: Variant = terrain_view.ray_point(camera, screen)
		if not point is Vector3:
			return
		command["intent"] = "move"
		command["target"] = Vector2(point.x, point.z)
	var shift_path: bool = queued and command["intent"] == "move"
	$HUD/Status.text = ("Точка добавлена в маршрут" if shift_path else "Приказ отдан") if _send_command(command, shift_path) else "Цель недоступна"


func _create_tower_hint() -> void:
	tower_hint = PanelContainer.new()
	tower_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tower_hint.theme = StoneSkin.theme()
	tower_hint.z_index = 2
	$HUD.add_child(tower_hint)
	tower_hint_text = Label.new()
	tower_hint_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tower_hint_text.add_theme_font_size_override("font_size", 14)
	tower_hint.add_child(tower_hint_text)
	tower_hint.hide()


func _tower_hint_for(building: Dictionary) -> String:
	var stats := simulation.tower_stats(building)
	var definition: Dictionary = simulation.content["buildings"][building["kind"]]
	var text := "%s · ур. %d\nУрон %.1f · Дальность %.1f кл.\nЗалп раз в %.2f с · Броня %.0f\nХП %.0f / %.0f" % [
		definition["name"], building["level"], stats["damage"], stats["range"], stats["interval"],
		simulation.building_armor(building), building["health"], simulation.building_max_health(building)]
	match stats["effect"]:
		"frost":
			text += "\nЗамедление %.0f%% на %.1f с" % [100.0 * stats["power"], stats["duration"]]
		"burn":
			text += "\nГорение %.1f ХП/с · %.1f с" % [stats["power"], stats["duration"]]
		"poison":
			text += "\nЯд %.1f ХП/с · %.1f с · снижает регенерацию" % [stats["power"], stats["duration"]]
		"mana_burn":
			text += "\nСжигает %.1f маны за выстрел" % stats["power"]
	return text


func _refresh_tower_hint() -> void:
	var now := Time.get_ticks_msec()
	if now < _next_hover_check:
		return
	_next_hover_check = now + 55
	if settings.visible or not build_action.is_empty() or get_viewport().gui_get_hovered_control() != null:
		tower_hint.hide()
		return
	_show_tower_under_cursor(get_viewport().get_mouse_position())


func _show_tower_under_cursor(mouse: Vector2) -> void:
	var body := _body_at(mouse)
	if body == null or not body.has_meta("anchor"):
		tower_hint.hide()
		return
	var building := simulation.building_at(body.get_meta("anchor"))
	if building.is_empty() or not simulation.content["buildings"][building["kind"]].has("damage"):
		tower_hint.hide()
		return
	tower_hint_text.text = _tower_hint_for(building)
	tower_hint.reset_size()
	var limit := get_viewport().get_visible_rect().end - tower_hint.size
	tower_hint.position = (mouse + Vector2(16, 23)).min(limit).max(Vector2.ZERO)
	tower_hint.show()


func _issue_engineer_order(screen: Vector2) -> void:
	var body := _body_at(screen)
	if body != null and body.has_meta("anchor"):
		var cell: Vector2i = body.get_meta("anchor")
		var target := simulation.building_at(cell)
		if int(target.get("owner", 0)) > 0 and int(target["owner"]) != 2:
			var ok := _send_command({"type": "engineer_repair", "engineer": selected_engineer, "cell": cell})
			$HUD/Status.text = "Инженер идёт чинить" if ok else "Ремонт недоступен"
			return
	var point: Variant = terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var ok := _send_command({"type": "engineer_move", "engineer": selected_engineer, "target": Vector2(point.x, point.z)})
		$HUD/Status.text = "" if ok else "Нет пути"


func _issue_order(screen: Vector2, queued: bool = false) -> void:
	if active_player == 2 and not simulation.hunt_started():
		$HUD/Status.text = "Тролль ещё в лагере"
		return
	var body := _body_at(screen)
	if active_player != 2 and body != null and body.has_meta("anchor"):
		var cell: Vector2i = body.get_meta("anchor")
		if simulation.building_at(cell).get("kind") == "tree":
			var accepted := _send_command({"type": "gather_wood", "cell": cell}, queued)
			$HUD/Status.text = "" if accepted else "К дереву нет подхода"
			return
	if simulation.warband.champions.has(active_player) and body != null:
		var target := {}
		if body.has_meta("player_id") and int(body.get_meta("player_id")) == 2:
			target["target_player"] = 2
		elif body.has_meta("worker_id") and simulation.crew_member(int(body.get_meta("worker_id"))).get("owner") == 2:
			target["target_worker"] = body.get_meta("worker_id")
		elif body.has_meta("anchor") and simulation.building_at(body.get_meta("anchor")).get("owner") == 2:
			target["cell"] = body.get_meta("anchor")
		if not target.is_empty():
			target["type"] = "attack"
			_send_command(target, queued)
			return
	if active_player == 2:
		if body != null:
			if _interact_with_shop(body, true, queued):
				return
			var command := {"type": "attack"}
			if body.has_meta("anchor") and simulation.building_at(body.get_meta("anchor")).get("owner") != active_player:
				command["cell"] = body.get_meta("anchor")
			elif body.has_meta("worker_id") and simulation.crew_member(body.get_meta("worker_id")).get("owner") != active_player:
				command["target_worker"] = body.get_meta("worker_id")
			elif body.has_meta("player_id") and int(body.get_meta("player_id")) != active_player:
				command["target_player"] = body.get_meta("player_id")
			if command.size() > 1:
				var accepted := _send_command(command, queued)
				$HUD/Status.text = "" if accepted else "Цель недоступна"
				return
	var point: Variant = terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var accepted := _send_command({
			"type": "move_to", "target": Vector2(point.x, point.z)
		}, queued)
		$HUD/Status.text = "" if accepted else "Путь недоступен"


func _body_at(screen: Vector2) -> StaticBody3D:
	if _hunter_blind():
		return null
	var origin := camera.project_ray_origin(screen)
	var end := origin + camera.project_ray_normal(screen) * camera.far
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var body := hit.get("collider") as StaticBody3D
	if body == null or body.collision_layer == 0:
		return null
	if body.has_meta("tree_mesh") and float(body.get_meta("tree_mesh").transparency) > 0.3:
		query.exclude = [body.get_rid()]
		var behind := get_world_3d().direct_space_state.intersect_ray(query)
		var other := behind.get("collider") as StaticBody3D
		if other != null and not other.has_meta("tree_mesh"):
			body = other
			hit = behind
	var ground: Variant = terrain_view.ray_point(camera, screen)
	if ground is Vector3 and origin.distance_to(ground) + 0.1 < origin.distance_to(hit["position"]):
		return null
	return body


func _pick(screen: Vector2, double_click: bool = false) -> void:
	var body := _body_at(screen)
	if active_player == 2 and body != null and _interact_with_shop(body, false):
		return
	selected_player = 0
	selected_squad.clear()
	selected_engineer = 0
	selected_building = null
	if tactics.mode in ["research", "elf_shop", "build", "specialize", "engineers", "woodcutters", "infantry", "champions", "wolves"]:
		tactics.close_panel()
	if body == null:
		return
	ui_sounds.play_effect("select")
	if body.has_meta("worker_id"):
		var id := int(body.get_meta("worker_id"))
		var worker := simulation.crew_member(id)
		if worker.get("kind") == "goblin_wave":
			if worker.get("owner") == active_player:
				$HUD/Status.text = "Гоблины следуют к флажку крепости"
			return
		if _can_select_crew(id):
			if double_click:
				_select_matching_units(id)
			else:
				selected_squad.append(id)
			selected_engineer = id if id < 0 and selected_squad.size() == 1 else 0
			$HUD/Status.text = "%s — уволить лесоруба" % preferences.binding_label("dismiss") if simulation.forestry.workers.has(id) else "%s — приказ отряду" % preferences.binding_label("order")
		return
	if body.has_meta("player_id"):
		selected_player = int(body.get_meta("player_id"))
	else:
		selected_building = body


func _select_matching_units(id: int) -> void:
	var signature := _crew_type(id)
	var region := get_viewport().get_visible_rect()
	region.end.y = minf(region.end.y, $HUD/Dock.get_global_rect().position.y)
	for candidate: int in worker_bodies:
		if _can_select_crew(candidate) and _crew_type(candidate) == signature and _inside_selection(region, worker_bodies[candidate]):
			selected_squad.append(candidate)


func _can_select_crew(id: int) -> bool:
	var worker := simulation.crew_member(id)
	return worker.get("owner") == active_player and worker.get("kind") != "goblin_wave"


func _crew_type(id: int) -> Array:
	var member := simulation.crew_member(id)
	var fallback := "engineer" if id < 0 else "woodcutter"
	return [member.get("kind", fallback), member.get("tier", 0)]


func _open_match_menu() -> void:
	selecting = false
	selection_box.hide()
	tower_hint.hide()
	_cancel_build()
	aimed_order = ""
	aimed_ability = ""
	camera.controls_locked = true
	camera.dragging = false
	match_menu.show()
	menu_content.get_node("Return").grab_focus()


func _close_match_menu() -> void:
	match_menu.hide()
	camera.controls_locked = false


func _open_settings() -> void:
	if not match_menu.visible:
		_open_match_menu()
	settings.open_panel()


func _apply_settings() -> void:
	var values: Dictionary = preferences.values
	$HUD/FocusElf.tooltip_text = "Выбрать своего персонажа и навести камеру · %s" % preferences.binding_label("focus")
	camera.edge_scroll = values["edge_scroll"]
	camera.arrow_keys = values["arrow_keys"]
	camera.invert_zoom = values["invert_zoom"]
	camera.pan_speed = values["camera_speed"]
	menu_button.tooltip_text = "Меню матча · %s" % preferences.binding_label("cancel")
	ui_sounds.volume_linear = values["interface"]
	combat_sounds.volume_linear = values["combat"]


func _make_board() -> void:
	terrain_view = TerrainView.new()
	add_child(terrain_view)
	terrain_view.configure(simulation.terrain, simulation.size, simulation.outpost_center(), simulation.biome)
	var atmosphere: Environment = $WorldEnvironment.environment.duplicate()
	var sun: DirectionalLight3D = $Sun
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#71869c")
	sky_material.sky_horizon_color = Color("#c4c6bc")
	sky_material.ground_bottom_color = Color("#504b40")
	var sky := Sky.new()
	sky.sky_material = sky_material
	atmosphere.sky = sky
	atmosphere.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	atmosphere.ambient_light_color = Color("#bcc7d0")
	atmosphere.ambient_light_energy = 0.32
	sun.shadow_normal_bias = 0.75
	sun.light_angular_distance = 0.35
	sun.directional_shadow_split_1 = 0.09
	sun.light_energy = 1.08
	sun.directional_shadow_max_distance = minf(155.0, simulation.size)
	match simulation.biome:
		"moor":
			sun.light_color = Color("#ffe0b9")
			atmosphere.fog_light_color = Color("#9b8d79")
			atmosphere.fog_density = 0.0032
		"alpine":
			sun.light_color = Color("#eafbff")
			atmosphere.fog_light_color = Color("#9faeb8")
			atmosphere.fog_density = 0.0037
		_:
			atmosphere.fog_light_color = Color("#879080")
			atmosphere.fog_density = 0.0022
	atmosphere.background_color = atmosphere.fog_light_color
	$WorldEnvironment.environment = atmosphere


func _toggle_grid() -> void:
	if grid_view != null:
		grid_view.visible = not grid_view.visible
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i: int in range(simulation.size + 1):
		for j: int in range(simulation.size):
			mesh.surface_add_vertex(_world(Vector2(i, j)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(i, j + 1)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(j, i)) + Vector3.UP * 0.025)
			mesh.surface_add_vertex(_world(Vector2(j + 1, i)) + Vector3.UP * 0.025)
	mesh.surface_end()
	grid_view = _add_mesh(self, mesh, _material(Color("#5b7868"), true))

func _make_units() -> void:
	for player_id: int in simulation.units:
		_make_unit(player_id)


func _make_unit(player_id: int) -> void:
	var unit: Unit = simulation.units[player_id]
	var champion := simulation.warband.champions.has(player_id)
	var capsule := CapsuleMesh.new()
	capsule.radius = float(unit.size) * 0.4
	capsule.height = 1.68 if champion else float(unit.size) * 1.25
	var shape := CapsuleShape3D.new()
	shape.radius = capsule.radius
	shape.height = capsule.height
	var color := Color("#ec8761") if player_id == 2 else PlayerColors.color(elf_colors.get(player_id, ""))
	var look := {} if player_id == 2 else ElfAppearance.normalize(elf_looks.get(player_id, {}))
	var body := _add_body(shape, capsule, _material(color), unit.definition, capsule.height * 0.5,
		"hunter" if player_id == 2 else "builder", 1, look, not champion)
	body.set_meta("player_id", player_id)
	body.set_meta("champion", champion)
	if player_id == 2:
		var status_fx := HunterStatusFx.new()
		body.add_child(status_fx)
		body.set_meta("status_fx", status_fx)
	if champion and body.has_meta("rig"):
		SceneDetails.arm_champion(body.get_meta("rig"), true)
	_add_health_bar(body, float(unit.size) * 0.8, capsule.height + 0.25)
	bodies[player_id] = body


func _add_body(shape: Shape3D, fallback: Mesh, material: Material, definition: Dictionary, center_y: float, kind: String,
		level: int = 1, appearance: Dictionary = {}, supplied: bool = false, shop: String = "attack") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("definition", definition)
	add_child(body)
	if kind == "gate":
		SceneDetails.make_gate(body, (fallback as BoxMesh).size, material.albedo_color, level)
		return body
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = center_y
	body.add_child(collider)
	if kind == "tree":
		return body
	var path: String = definition["model"]
	var model: PackedScene
	if kind not in ["builder", "hunter"] and not path.is_empty() and ResourceLoader.exists(path):
		model = load(path) as PackedScene
	if model:
		body.add_child(model.instantiate())
	else:
		if kind == "builder" or kind == "hunter":
			var rig := SceneDetails.make_supplied_unit(body, center_y * 2.0, material.albedo_color, kind == "hunter", appearance) if supplied else SceneDetails.make_unit(body, center_y * 2.0, material.albedo_color, kind == "hunter", appearance)
			body.set_meta("rig", rig)
		else:
			SceneDetails.make_building(body, kind, (fallback as BoxMesh).size, material.albedo_color, level, shop)
	return body


func _make_indicators() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.47
	torus.outer_radius = 0.53
	ring = _add_mesh(self, torus, _material(Color("#fce68a"), true))
	route_view = _add_mesh(self, route_mesh, _material(Color("#7cf0fc"), true))
	_add_mesh(self, attack_mesh, _material(Color("#ffbd57"), true))
	tower_effects = Node3D.new()
	tower_effects.name = "TowerEffects"
	add_child(tower_effects)
	rally_flag = SceneDetails.make_rally_flag(self)


func _refresh_rally_flag(cell: Vector2i) -> void:
	var building := simulation.building_at(cell)
	var point: Variant = building.get("rally")
	rally_flag.visible = not spectator and building.get("owner") == active_player and point is Vector2
	if rally_flag.visible:
		rally_flag.position = _world(point)


func _make_elf_bag() -> void:
	elf_bag_row.add_theme_stylebox_override("panel", StoneSkin.panel(8))
	StoneSkin.title($HUD/BuilderBag/Contents/Title)
	var slots: GridContainer = $HUD/BuilderBag/Contents/Slots
	for slot: int in range(MatchState.ELF_BAG_SLOTS):
		var button := Button.new()
		button.custom_minimum_size = Vector2(38, 38)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_use_elf_slot.bind(slot))
		slots.add_child(button)
		var icon := RtsIcon.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		elf_bag_icons.append(icon)


func _use_elf_slot(slot: int) -> void:
	_send_command({"type": "use_item", "slot": slot})


func _refresh_elf_bag(cell: Vector2i) -> void:
	var building := simulation.building_at(cell)
	var own_shop: bool = building.get("kind") == "elf_shop" and building.get("owner") == active_player
	elf_bag_row.visible = active_player != 2 and not spectator and (own_shop or (selected_player == active_player and selected_building == null))
	if not elf_bag_row.visible:
		return
	var items := simulation.elf_bag(active_player)
	for slot: int in range(items.size()):
		var icon := elf_bag_icons[slot]
		var button := icon.get_parent() as Button
		var item: Dictionary = simulation.content["elf_supplies"].get(items[slot], {})
		var hotkey: String = preferences.binding_label("item_%d" % slot)
		button.disabled = item.is_empty()
		button.tooltip_text = "Свободная ячейка · %s" % hotkey if item.is_empty() else "%s · %s\n%s" % [item["name"], hotkey, item["description"]]
		icon.show_mark("" if item.is_empty() else "supply:" + str(items[slot]))


func _refresh_view(alpha: float) -> void:
	footprints.begin_frame(active_player)
	_refresh_building_bodies()
	_refresh_crew(alpha)
	var was_spectator := spectator
	spectator = simulation.units[active_player].health <= 0.0
	if spectator and not was_spectator:
		selecting = false
		selection_box.hide()
		aimed_order = ""
		aimed_ability = ""
		selected_squad.clear()
		selected_building = null
		tactics.close_panel()
		_cancel_build()
		$HUD/Status.text = "Наблюдатель · союзник может призвать героя из казармы Т3"
	elif was_spectator and not spectator:
		selected_player = active_player
		selected_building = null
		camera.set_focus(simulation.units[active_player].position)
		$HUD/Status.text = "Герой людей вернулся в бой"
	for player: int in simulation.units:
		if simulation.units[player].health <= 0.0:
			continue
		var existing: StaticBody3D = bodies.get(player)
		if existing != null and existing.get_meta("champion") != simulation.warband.champions.has(player):
			remove_child(existing)
			existing.queue_free()
			bodies.erase(player)
		if not bodies.has(player):
			_make_unit(player)
	_refresh_construction()
	for player_id: int in bodies.keys():
		var unit: Unit = simulation.units[player_id]
		var body: StaticBody3D = bodies[player_id]
		if unit.health <= 0.0:
			if selected_player == player_id:
				selected_player = 0
			if body.get_meta("rig", null) is SuppliedActor and body.visible:
				var actor: SuppliedActor = body.get_meta("rig")
				actor.reparent(self, true)
				actor.fall()
			remove_child(body)
			body.queue_free()
			bodies.erase(player_id)
			continue
		body.position = _world(unit.previous_position.lerp(unit.position, alpha))
		if player_id == 2:
			var status_fx: HunterStatusFx = body.get_meta("status_fx")
			status_fx.refresh(unit.has_effect("burn", simulation.tick), unit.has_effect("poison", simulation.tick),
				simulation.hunter_slow() > 0.0, (simulation.tick + alpha) / simulation.ticks_per_second)
		var maximum := simulation.hunter_max_health() if player_id == 2 else float(unit.definition["health"])
		_update_health_bar(body, unit.health, maximum, selected_player == player_id)
		if body.has_meta("rig"):
			var rig: Node3D = body.get_meta("rig")
			var project: Dictionary = simulation.construction.get(player_id, {})
			var work_direction := Vector2.ZERO
			if int(project.get("elapsed", 0)) > 0:
				var area: Rect2i = project["area"]
				work_direction = Rect2(area).get_center() - unit.position
			elif simulation.gathering.has(player_id) and unit.path.is_empty():
				work_direction = Vector2(simulation.gathering[player_id]["tree"]) + Vector2(0.5, 0.5) - unit.position
			else:
				var cell: Variant = simulation.gate_repairs.find_key(player_id)
				if cell is Vector2i and simulation.buildings.has(cell):
					work_direction = simulation.hunter_building_point(cell, simulation.buildings[cell]["kind"]) - unit.position
			var movement := unit.position - unit.previous_position
			if rig is SuppliedActor:
				var now := (simulation.tick + alpha) / simulation.ticks_per_second
				var speed := simulation.movement_speed(player_id)
				if player_id == 2:
					SceneDetails.update_troll_equipment(rig, simulation.hunter_attack_power(), simulation.hunter_armor(), simulation.hunter_inventory)
					var phase := simulation.hunter_swing_phase(alpha)
					if phase >= 0.0:
						rig.stride(Vector2.ZERO, simulation.hunter_swing_target - unit.position, now, speed,
							phase, simulation.hunter_swing_impact_phase())
					else:
						var rage: Dictionary = unit.effects.get("berserk", {})
						rig.stride(movement, Vector2.ZERO, now, speed, -1.0, 0.35, int(rage.get("until", 0)))
				else:
					rig.stride(movement, work_direction, now, speed)
			else:
				SceneDetails.animate_unit(rig, movement, work_direction, simulation.tick + alpha)
				if simulation.warband.champions.has(player_id):
					_animate_fighter(rig, simulation.warband.champions[player_id], alpha)
	_refresh_visibility(alpha)
	_refresh_tree_transparency(get_process_delta_time())
	footprints.end_frame()
	_refresh_income_popups(alpha)
	_refresh_damage_popups(alpha)
	_refresh_hunter_impacts()
	_refresh_attacks(alpha)
	_refresh_combat_sounds()
	_refresh_game_status()
	_refresh_ability_effects()
	_refresh_ping_markers(alpha)
	tactics.refresh()
	minimap.visible = not _hunter_blind()
	minimap.refresh(active_player)
	var active: Unit = simulation.units[active_player]
	$HUD/Resources.refresh(simulation, active_player)
	var elapsed := floori(float(simulation.tick) / simulation.ticks_per_second)
	$HUD/Time.text = "%02d:%02d" % [floori(float(elapsed) / 60.0), elapsed % 60]
	var troll_view := active_player == 2
	var play_trade := troll_view and simulation.winner.is_empty() and active.health > 0.0
	if play_trade and int(simulation.hunter_shop_arrival.get("tick", -1)) > last_shop_arrival:
		last_shop_arrival = int(simulation.hunter_shop_arrival["tick"])
		trade.open_shop(simulation.hunter_shop_arrival["shop"])
	trade.refresh(play_trade)
	var building_cell: Vector2i = selected_building.get_meta("anchor") if selected_building != null else Vector2i(-1, -1)
	hunter_hud.refresh(active_player, selected_player, simulation.winner.is_empty() and active.health > 0.0, building_cell,
		not selected_squad.is_empty() and selected_player != active_player, _has_combat_selection(), aimed_order)
	building_queue.refresh(simulation, active_player, building_cell)
	_refresh_rally_flag(building_cell)
	_refresh_elf_bag(building_cell)
	if not simulation.winner.is_empty() and not $HUD/Result.visible:
		_cancel_build()
		$HUD/Result/Content/Summary.text = "Люди победили" if simulation.winner == "builders" else "Тролль победил"
		$HUD/Result.show()
	route_mesh.clear_surfaces()
	_refresh_upgrade_button()
	_refresh_gate_button()
	_refresh_selection()
	faction_dock.refresh()


func _refresh_selection() -> void:
	vitals.hide()
	_refresh_squad_rings()
	if selected_engineer != 0 and not simulation.engineers.crew.has(selected_engineer):
		selected_engineer = 0
		selected_player = active_player
	ring.visible = selected_player != 0 or selected_building != null or selected_engineer != 0
	if not selected_squad.is_empty() and selected_player == 0:
		ring.hide()
		if selected_squad.size() == 1:
			var id := int(selected_squad[0])
			var member := simulation.crew_member(id)
			var unit: Unit = member["unit"]
			if simulation.forestry.workers.has(id):
				var tier: Dictionary = simulation.content["forestry"]["tiers"][str(member["tier"])]
				_set_card(tier["name"], RtsIcon.crew_portrait("woodcutter", member["tier"]), unit.health, simulation.content["forestry"]["worker_health"],
					"Груз %d/%d · %s — уволить" % [member["load"], member["capacity"], preferences.binding_label("dismiss")])
				_draw_selection_route(unit, worker_bodies[id].position)
				return
			if id >= 0:
				var stats := "Урон %.0f · Скорость %.1f" % [unit.definition["damage"], unit.speed]
				var waypoints: Array = member.get("waypoints", [])
				if member["kind"] in ["wolf", "infantry"]:
					stats += "\n%s + %s — добавить точку (%d)" % [preferences.binding_label("queue"), preferences.binding_label("order"), waypoints.size()]
				_set_card(unit.definition["name"], RtsIcon.crew_portrait(member["kind"], member["tier"]), unit.health, unit.definition["health"], stats)
				_draw_selection_route(unit, worker_bodies[id].position, waypoints)
				return
			selected_engineer = id
		else:
			var hint := "%s — приказ бойцам" % preferences.binding_label("order")
			if active_player != 2:
				hint += " · %s — распустить" % preferences.binding_label("dismiss")
			_set_card("Отряд · %d" % selected_squad.size(), _squad_portrait(), 0, 0, hint)
			return
	if selected_engineer != 0:
		var engineer: Dictionary = simulation.engineers.crew[selected_engineer]
		var data: Dictionary = simulation.content["engineers"]["tiers"][str(engineer["tier"])]
		var unit: Unit = engineer["unit"]
		_set_ring(worker_bodies[selected_engineer].position, Vector2.ONE)
		_draw_selection_route(unit, worker_bodies[selected_engineer].position)
		_set_card(data["name"], RtsIcon.crew_portrait("engineer", engineer["tier"]), unit.health, float(data["health"]), "Ремонт +%d ХП за такт\n%s — приказ · %s — распустить" % [
			data["repair"], preferences.binding_label("order"), preferences.binding_label("dismiss")])
	elif selected_player != 0:
		var unit: Unit = simulation.units[selected_player]
		var body: StaticBody3D = bodies[selected_player]
		_set_ring(body.position, Vector2.ONE * unit.size)
		_draw_selection_route(unit, body.position)
		var orders: Array = simulation.unit_orders.get(selected_player, [])
		var suffix := "\nВ очереди %d" % orders.size() if selected_player == active_player and not orders.is_empty() else ""
		_show_vitals(unit, selected_player)
		if selected_player == 2:
			var stats := "Атака по пути" if unit.march_target.is_finite() else ""
			var effects := _effect_summary(unit)
			if effects != "Без эффектов":
				stats += ("\n" if not stats.is_empty() else "") + effects
			_set_card(unit.definition["name"], "hunter", unit.health, simulation.hunter_max_health(), stats + suffix)
		else:
			var stats := ""
			var effects := _effect_summary(unit)
			if effects != "Без эффектов":
				stats += ("\n" if not stats.is_empty() else "") + effects
			var face := "champion" if simulation.warband.champions.has(selected_player) else "elf"
			_set_card(unit.definition["name"], face, unit.health, float(unit.definition["health"]), stats + suffix)
	elif selected_building != null:
		_show_building_card()
	else:
		_set_card("Нет выделения", "", 0.0, 0.0, "")


func _squad_portrait() -> String:
	var first := _crew_type(selected_squad[0])
	for id: int in selected_squad:
		var other := _crew_type(id)
		if other[0] != first[0]:
			return "helmet"
		if other[1] != first[1]:
			first[1] = 1
	return RtsIcon.crew_portrait(first[0], first[1])


func _refresh_squad_rings() -> void:
	var living := PackedInt32Array()
	for id: int in selected_squad:
		if worker_bodies.has(id) and simulation.crew_member(id).get("owner") == active_player:
			living.append(id)
			var marker: MeshInstance3D = squad_rings.get(id)
			if marker == null:
				marker = _add_mesh(self, ring.mesh, ring.material_override)
				squad_rings[id] = marker
			marker.position = worker_bodies[id].position + Vector3.UP * 0.05
	for id: int in squad_rings.keys():
		if not living.has(id):
			squad_rings[id].queue_free()
			squad_rings.erase(id)
	selected_squad = living


func _animate_fighter(rig: Node3D, member: Dictionary, alpha: float) -> void:
	var age := simulation.tick + alpha - int(member["swing"])
	if age >= 9.0:
		return
	SceneDetails.animate_swing(rig, member["facing"], clampf((age + 2.5) / 9.0, 0.0, 1.0), 0.28)


func _draw_selection_route(unit: Unit, origin: Vector3, waypoints: Array = []) -> void:
	var offset := Vector3.UP * 0.07
	var points := PackedVector3Array([origin + offset])
	for cell: Vector2i in unit.path:
		var point := unit.center(cell)
		if active_player == 2 and not simulation.hunter_can_see(point):
			break
		points.append(_world(point) + offset)
	for job: Dictionary in waypoints:
		var point: Vector2 = job["target"]
		points.append(_world(point) + offset)
	if points.size() < 2:
		return
	route_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point: Vector3 in points:
		route_mesh.surface_add_vertex(point)
	route_mesh.surface_end()


func _refresh_crew(alpha: float) -> void:
	for id: int in worker_bodies.keys():
		if simulation.crew_member(id).is_empty():
			worker_bodies[id].queue_free()
			worker_bodies.erase(id)
	var crew := simulation.forestry.workers.duplicate()
	crew.merge(simulation.engineers.crew)
	crew.merge(simulation.warband.fighters)
	for id: int in crew:
		var worker: Dictionary = crew[id]
		var engineer := id < 0
		var fighter := simulation.warband.fighters.has(id)
		var wolf: bool = worker.get("kind") == "wolf"
		var raid: bool = worker.get("kind") == "goblin_wave"
		var tier := int(worker.get("tier", 1))
		var unit: Unit = worker["unit"]
		var body: StaticBody3D = worker_bodies.get(id)
		if body == null:
			body = StaticBody3D.new()
			add_child(body)
			var team := PlayerColors.color(elf_colors.get(int(worker["owner"]), ""))
			var new_rig: Node3D
			if wolf:
				new_rig = SceneDetails.make_wolf(body)
			elif raid:
				new_rig = CrewModels.make_raid(body, int(unit.definition["members"]), tier)
			elif engineer or fighter:
				new_rig = CrewModels.make(body, engineer, tier, team)
			else:
				var clothes := team.lerp(Color("#c98d52"), 0.28)
				new_rig = SceneDetails.make_worker(body, 1.05, clothes)
				body.set_meta("cargo", SceneDetails.make_lumber_load(new_rig))
			var shape := CapsuleShape3D.new()
			shape.radius = float(new_rig.get_meta("pick_radius", 0.27))
			shape.height = float(new_rig.get_meta("model_height", 1.08))
			var collider := CollisionShape3D.new()
			collider.shape = shape
			collider.position.y = shape.height * 0.5
			body.add_child(collider)
			body.set_meta("worker_id", id)
			body.set_meta("rig", new_rig)
			_add_health_bar(body, 0.6, shape.height + 0.09)
			worker_bodies[id] = body
		body.position = _world(unit.previous_position.lerp(unit.position, alpha))
		var shown: bool
		if wolf or raid:
			shown = active_player == 2 or simulation.elf_can_see(unit.position)
		else:
			shown = active_player != 2 or simulation.hunter_can_see(unit.position)
		_set_body_visibility(body, shown)
		footprints.sample(unit, Vector2(body.position.x, body.position.z), int(worker["owner"]), "wolf" if wolf else "boot", shown)
		if not shown:
			continue
		var direction := Vector2.ZERO
		var full_health: float
		if engineer:
			var target: Vector2i = worker["target"]
			if worker["working"] and simulation.buildings.has(target):
				direction = simulation.hunter_building_point(target, simulation.buildings[target]["kind"]) - unit.position
			full_health = float(simulation.content["engineers"]["tiers"][str(worker["tier"])]["health"])
		elif fighter:
			full_health = float(unit.definition["health"])
		else:
			var target: Vector2i = worker["tree"]
			if target != Vector2i(-1, -1) and unit.path.is_empty():
				direction = Vector2(target) + Vector2(0.5, 0.5) - unit.position
			_refresh_lumber_cargo(body, worker, alpha)
			full_health = float(simulation.content["forestry"]["worker_health"])
		if wolf:
			SceneDetails.animate_wolf(body.get_meta("rig"), unit.position - unit.previous_position, worker["facing"], simulation.tick + alpha, int(worker["swing"]))
		elif raid:
			CrewModels.animate_raid(body.get_meta("rig"), unit.position - unit.previous_position, worker["facing"], simulation.tick + alpha, int(worker["swing"]))
		else:
			SceneDetails.animate_unit(body.get_meta("rig"), unit.position - unit.previous_position, direction, simulation.tick + alpha)
			if fighter:
				_animate_fighter(body.get_meta("rig"), worker, alpha)
		_update_health_bar(body, unit.health, full_health, id == selected_engineer or selected_squad.has(id))
	for cell: Vector2i in stump_bodies.keys():
		if not simulation.forestry.stumps.has(cell) or not simulation.building_at(cell).is_empty():
			stump_bodies[cell].queue_free()
			stump_bodies.erase(cell)
	for cell: Vector2i in simulation.forestry.stumps:
		var stump: Node3D = stump_bodies.get(cell)
		if stump == null:
			if not simulation.building_at(cell).is_empty():
				continue
			stump = Node3D.new()
			add_child(stump)
			stump.position = _world(Vector2(cell) + Vector2(0.5, 0.5))
			SceneDetails.make_stump(stump)
			stump_bodies[cell] = stump
		stump.visible = active_player != 2 or simulation.hunter_can_see(Vector2(stump.position.x, stump.position.z))


func _refresh_lumber_cargo(body: StaticBody3D, worker: Dictionary, alpha: float) -> void:
	var cargo: Node3D = body.get_meta("cargo")
	cargo.visible = bool(worker["returning"]) and int(worker["load"]) > 0
	var unloading: Node3D = body.get_meta("unloading") if body.has_meta("unloading") else null
	var elapsed := (simulation.tick + alpha - int(worker.get("unloaded_tick", -100))) / simulation.ticks_per_second
	if elapsed < 0.0 or elapsed >= 0.52:
		if unloading != null:
			unloading.hide()
		return
	if unloading == null:
		unloading = Node3D.new()
		unloading.name = "UnloadingTimber"
		body.add_child(unloading)
		unloading.top_level = true
		SceneDetails.make_timber_bundle(unloading)
		body.set_meta("unloading", unloading)
	var from: Vector2 = worker["unloaded_from"]
	var mill: Vector2i = worker["mill"]
	var center := simulation.hunter_building_point(mill, "mill")
	var landing := from.lerp(center, 0.46)
	var travel := smoothstep(0.0, 0.40, elapsed)
	var height := lerpf(0.76, 0.09, travel) + sin(travel * PI) * 0.13
	unloading.global_position = _world(from.lerp(landing, travel)) + Vector3.UP * height
	var toward := center - from
	unloading.rotation = Vector3(0.0, atan2(-toward.x, -toward.y) + travel * 0.24, sin(travel * PI) * 0.38)
	for index: int in range(unloading.get_child_count()):
		var beam := unloading.get_child(index) as Node3D
		beam.position.y = (index - 1) * 0.092 * (1.0 - travel)
		beam.position.z = lerpf((index % 2) * 0.025, (index - 1) * 0.15, travel)
	unloading.show()


func _show_building_card() -> void:
	var definition: Dictionary = selected_building.get_meta("definition")
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	var kind: String = building["kind"]
	var footprint := simulation._building_area(anchor, kind)
	_set_ring(_world(Rect2(footprint).get_center()), Vector2(footprint.size))
	if kind == "shop":
		var shop: Dictionary = simulation.hunter_outpost["shops"][building["shop"]]
		_set_card(shop["name"], kind, 0.0, 0.0, "")
		return
	if kind == "tree":
		_set_card(definition["name"], kind, 0.0, 0.0, "Древесина %d\n%s — добывать" % [int(building["wood"]), preferences.binding_label("order")])
		return
	var stats := "Уровень %d" % int(building["level"])
	if kind == "barracks":
		stats += "\nПехота %d/%d" % [simulation.army_count(int(building["owner"]), "hire_infantry", true), simulation.content["military"]["infantry"]["limit"]]
	elif kind == "hunter_camp":
		if active_player == 2:
			stats += "\nВолки %d/%d" % [simulation.army_count(2, "hire_wolf", true), simulation.content["military"]["wolves"]["limit"]]
		else:
			stats += "\nРазрушение крепости приносит людям победу"
	elif kind == "mill":
		stats = "Лесорубы %d/%d" % [simulation.forestry.staff(anchor), simulation.forestry.capacity(simulation)]
	elif kind == "repair":
		stats += "\nИнженеры %d/3 · доступен T%d" % [simulation.engineer_count(int(building["owner"]), true), building["level"]]
	var queued: bool = building["owner"] == active_player and (simulation.upgrades.has(anchor) or simulation.building_orders.has(anchor))
	if building["owner"] == active_player and not queued and simulation.supports_rally(building) and not building.has("rally"):
		stats += " · %s — точка сбора" % preferences.binding_label("order")
	if building["owner"] == active_player and not queued:
		var upgrade := simulation.building_order_info(active_player, anchor, "upgrade_building")
		if upgrade.has("price"):
			stats += "   ·   След. уровень %s" % _upgrade_price_text(upgrade["price"])
		elif kind == "wall" and int(building["level"]) < 6:
			stats += "   ·   Ратуша %d ур." % ceili((float(building["level"]) + 1.0) * 0.5)
	match kind:
		"wall":
			var tiers: Array = definition["tiers"]
			stats += "\n%s" % tiers[int(building["level"]) - 1]
		"gate":
			stats += "   ·   " + ("Открыты" if building["open"] else "Закрыты")
			if simulation.gate_repairs.has(anchor):
				stats += "   ·   Ремонт"
		"camp":
			stats += "\n%s · +%d золота/с" % [definition["tiers"][int(building["level"])], simulation.camp_income(building)]
		"mine":
			stats += "\n%s" % definition["tiers"][int(building["level"]) - 1]
	if definition.has("resource"):
		stats += "\nДоход +%.1f/с" % simulation.building_income(building)
	if definition.has("damage"):
		var data := simulation.tower_stats(building)
		stats += "\nУрон %.1f · %.1f кл. · интервал %.2f с" % [data["damage"], data["range"], data["interval"]]
	elif kind == "watch":
		stats += "\nОбнаружение %.0f кл." % simulation.watch_sight(building)
	if queued:
		stats = stats.replace("\n", " · ")
	_set_card(definition["name"], _structure_icon(kind), float(building["health"]), simulation.building_max_health(building), stats)


func _set_ring(center: Vector3, footprint: Vector2) -> void:
	ring.position = center + Vector3.UP * 0.04
	ring.scale = Vector3(footprint.x, 1.0, footprint.y)


func _show_vitals(unit: Unit, player: int) -> void:
	vitals.show()
	vitals.get_node("Mana").max_value = simulation.max_mana(player)
	vitals.get_node("Mana").value = unit.mana
	vitals.get_node("ManaText").text = "%d / %d" % [roundi(unit.mana), roundi(simulation.max_mana(player))]
	var xp: ProgressBar = vitals.get_node("XP")
	xp.visible = player == 2
	var level := simulation.hero.level if player == 2 else maxi(1, simulation.tech_level(player))
	vitals.get_node("Level").text = "Ур. %d" % level
	if player == 2:
		var capped := level >= int(simulation.hero.rules["level_cap"])
		xp.max_value = simulation.hero.next_xp()
		xp.value = xp.max_value if capped else simulation.hero.xp
		xp.tooltip_text = "Максимальный уровень" if capped else "Опыт · %d / %d" % [int(xp.value), int(xp.max_value)]


func _set_card(title: String, icon: String, current_health: float, max_health: float, description: String) -> void:
	selection_stats.visible = not description.is_empty()
	if info.text != title:
		info.text = title
		var title_width := info.get_theme_font("font").get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		info.add_theme_font_size_override("font_size", clampi(floori(42.0 * 460.0 / maxf(1, title_width)), 25, 42))
	if selection_stats.text != description:
		selection_stats.text = description
	portrait.show_mark(icon)
	health_row.visible = max_health > 0.0
	if health_row.visible:
		health_bar.max_value = max_health
		health_bar.value = current_health
		var text := "%d / %d" % [roundi(current_health), roundi(max_health)]
		if health_value.text != text:
			health_value.text = text


func _world(point: Vector2) -> Vector3:
	return terrain_view.point(point)


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _material(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _make_construction() -> void:
	var wall_width := float(simulation.content["buildings"]["wall"]["size"]) - 0.02
	wall_mesh.size = Vector3(wall_width, 1.15, wall_width)
	var tower_width := float(simulation.content["buildings"]["tower"]["size"]) - 0.02
	var camp_width := float(simulation.content["buildings"]["camp"]["size"]) - 0.02
	tower_mesh.size = Vector3(tower_width, 2.6, tower_width)
	camp_mesh.size = Vector3(camp_width, 1.8, camp_width)
	var gate_definition: Dictionary = simulation.content["buildings"]["gate"]
	var gate_depth := float(gate_definition["depth"])
	gate_mesh.size = Vector3(float(gate_definition["size"]), 1.7, gate_depth)
	tree_mesh.size = Vector3(0.88, 2.1, 0.88)
	shop_mesh.size = Vector3(0.98, 1.9, 0.98)
	for kind: String in simulation.content["buildings"]:
		var definition: Dictionary = simulation.content["buildings"][kind]
		var width := float(definition["size"]) - 0.03
		var shape := BoxMesh.new()
		var height := 1.55
		if definition.has("damage") or kind == "watch":
			height = 2.55
		elif kind == "hunter_camp":
			height = 3.12
		elif kind == "research":
			height = SceneDetails.ResearchCenter.height(1, width)
		elif kind == "barracks":
			height = SceneDetails.Barracks.height(1, width)
		shape.size = Vector3(width, height, width)
		extra_meshes[kind] = shape
	ghost_material = _material(Color.WHITE, true)
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost = _add_mesh(self, wall_mesh, ghost_material)
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var indicator := ImmediateMesh.new()
	indicator.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex: Vector3 in [Vector3(-0.24, 0, 0), Vector3(0.24, 0, 0), Vector3(0, 0, 0.42)]:
		indicator.surface_add_vertex(vertex)
	indicator.surface_end()
	var arrow_material := _material(Color("#ffe3a1"), true)
	arrow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ghost_facing = _add_mesh(ghost, indicator, arrow_material)
	ghost_facing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.hide()
	for cell: Vector2i in simulation.buildings:
		_sync_building(cell)


func _sync_building(cell: Vector2i) -> void:
	if building_bodies.has(cell):
		var old: StaticBody3D = building_bodies[cell]
		if selected_building == old:
			selected_building = null
		remove_child(old)
		old.queue_free()
		building_bodies.erase(cell)
	if simulation.buildings.has(cell):
		building_bodies[cell] = _make_building_body(cell, simulation.buildings[cell], false)


func _shop_stage() -> int:
	# All merchants follow the fortress visually, without gating their stock.
	var fortress: Dictionary = simulation.buildings.get(simulation.hunter_camp, {})
	return clampi(int(fortress.get("level", 1)), 1, SceneDetails.TradeBuilding.LODGES.size())


func _make_building_body(cell: Vector2i, building: Dictionary, memory: bool) -> StaticBody3D:
	var kind: String = building["kind"]
	var definition: Dictionary = simulation.content["buildings"][kind]
	var mesh := _building_mesh(kind)
	var color := Color("#9e9c8d")
	match kind:
		"tower":
			color = Color("#568b9d")
		"camp":
			color = PlayerColors.color(elf_colors.get(int(building["owner"]), ""))
		"tree":
			color = Color("#526d47")
		"shop":
			color = Color(simulation.hunter_outpost["shops"][building["shop"]]["color"])
		"gate":
			color = PlayerColors.color(elf_colors.get(int(building["owner"]), ""))
		"wall":
			var palette: Array[Color] = [Color("#967d5d"), Color("#ad9576"), Color("#97a297"), Color("#768e99"), Color("#a296c7"), Color("#92c5b8")]
			color = palette[clampi(int(building["level"]) - 1, 0, palette.size() - 1)]
		"elf_shop":
			color = Color("#8aaf86")
		"repair":
			color = Color("#be9967")
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	var level := int(building["level"])
	var stage := _shop_stage() if kind == "shop" else level
	if kind == "research":
		shape.size.y = SceneDetails.ResearchCenter.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "barracks":
		shape.size.y = SceneDetails.Barracks.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "camp":
		shape.size.y = SceneDetails.town_hall_height(level, minf(mesh.size.x, mesh.size.z))
	elif kind == "mill":
		shape.size.y = SceneDetails.SAWMILL_HEIGHT * minf(mesh.size.x, mesh.size.z)
	elif kind == "mine":
		shape.size.y = SceneDetails.GoldMine.height(level, minf(mesh.size.x, mesh.size.z))
	elif kind in ["crystal", "shop"]:
		shape.size.y = SceneDetails.TradeBuilding.height(kind, stage, minf(mesh.size.x, mesh.size.z))
	elif definition.has("damage") or kind == "watch":
		shape.size.y = SceneDetails.tower_height(kind, level)
	var material := _material(_tower_color(kind) if definition.has("damage") and kind != "tower" else color)
	var body := _add_body(shape, mesh, material, definition, shape.size.y * 0.5, kind, stage, {}, false, building.get("shop", "attack"))
	var turns := int(building.get("turns", simulation.placement_turns(cell, kind, 0)))
	body.rotation.y = turns * PI * 0.5
	if not memory and definition.has("health"):
		var roof_height := float(body.get_meta("gate_top", shape.size.y))
		# Allow for the back half of the roof in the angled camera view.
		var depth := shape.size.z if turns % 2 == 0 else shape.size.x
		var clearance := minf(1.35, depth * 0.58) if kind not in ["gate", "wall"] else 0.0
		if kind in ["research", "barracks"]:
			# The tallest details sit near the middle of the roof.
			clearance = depth * 0.32
		_add_health_bar(body, minf(mesh.size.x, 2.25), roof_height + 0.22 + clearance)
		body.get_meta("health").rotation.y = -body.rotation.y
	body.set_meta("anchor", cell)
	body.set_meta("level", level)
	body.set_meta("kind", kind)
	body.position = _world(Rect2(simulation._building_area(cell, kind, turns)).get_center())
	if kind == "tree":
		ForestModels.add_tree(body, simulation.biome, cell)
		body.rotation.y = fposmod(float(cell.x * 19 + cell.y * 7), TAU)
	if kind == "gate":
		body.set_meta("gate_open", building["open"])
		var axis := body.transform.basis.x
		var across := Vector2(axis.x, axis.z) * 1.8
		var center := Vector2(body.position.x, body.position.z)
		var positive := simulation.terrain.elevation(center + across)
		var negative := simulation.terrain.elevation(center - across)
		body.set_meta("gate_swing_direction", -1.0 if positive > negative + 0.08 else 1.0)
		SceneDetails.pose_gate(body, float(building["open"]))
	if kind == "shop":
		body.set_meta("shop_stage", stage)
		var shop: Dictionary = simulation.hunter_outpost["shops"][building["shop"]]
		SceneDetails.mark_shop(body, shop["name"], color, shape.size.y)
	if memory:
		body.collision_layer = 0
		SceneDetails.tint_memory(body)
	return body


func _begin_build(action: String) -> void:
	if active_player == 2 or not simulation.winner.is_empty() or simulation.warband.champions.has(active_player):
		return
	var unit: Unit = simulation.units[active_player]
	if unit.health <= 0.0:
		return
	build_turns = 0
	build_action = action
	var kind := simulation.build_kind(action)
	if kind.is_empty():
		return
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = ""
	ghost.mesh = _building_mesh(kind)
	$HUD/Status.text = ""
	_update_ghost()


func _cancel_build() -> void:
	build_action = ""
	ghost.hide()
	$HUD/Status.text = ""


func _update_ghost() -> void:
	if build_action.is_empty():
		return
	var cursor := get_viewport().get_mouse_position()
	var point: Variant = terrain_view.ray_point(camera, cursor)
	ghost.visible = point is Vector3 and get_viewport().gui_get_hovered_control() == null
	if not ghost.visible:
		return
	var cell := Vector2i(floori(point.x), floori(point.z))
	var reason := simulation.build_error(active_player, build_action, cell, build_turns, preferences.binding_held("queue"))
	var building := simulation.building_at(cell)
	var removing := build_action == "remove_wall"
	var anchor := simulation.building_anchor(cell) if removing else cell
	var kind := simulation.build_kind(build_action)
	if kind == "gate" and not removing:
		anchor = simulation.terrain.gate_anchor_at(anchor)
	if removing:
		kind = building.get("kind", kind)
	var turns := int(building.get("turns", 0)) if removing else simulation.placement_turns(anchor, kind, build_turns)
	ghost.rotation.y = turns * PI * 0.5
	var mesh := _building_mesh(kind)
	ghost.mesh = mesh
	ghost_facing.visible = not removing
	ghost_facing.position = Vector3(0, mesh.size.y * 0.5 + 0.035, mesh.size.z * 0.33)
	ghost.position = _world(Rect2(simulation._building_area(anchor, kind, turns)).get_center()) + Vector3.UP * mesh.size.y * 0.5
	ghost.scale = Vector3.ONE * (1.04 if removing else 1.0)
	ghost_material.albedo_color = Color(0.27, 1, 0.53, 0.54) if reason.is_empty() else Color(1, 0.24, 0.24, 0.54)
	if not reason.is_empty():
		$HUD/Status.text = reason
	elif removing:
		$HUD/Status.text = "%s — снести сооружение" % preferences.binding_label("select")
	else:
		$HUD/Status.text = "%s — поставить · %s — в очередь · %s — повернуть" % [
			preferences.binding_label("select"), preferences.binding_label("queue"), preferences.binding_label("rotate")]


func _confirm_build(screen: Vector2, queued: bool = false) -> void:
	var point: Variant = terrain_view.ray_point(camera, screen)
	if point is Vector3:
		var cell := Vector2i(floori(point.x), floori(point.z))
		var anchor := simulation.building_anchor(cell)
		var reason := simulation.build_error(active_player, build_action, cell, build_turns, queued)
		var command := {"type": build_action, "cell": cell, "turns": build_turns}
		if build_action.begins_with("build:"):
			command["type"] = "build_structure"
			command["kind"] = simulation.build_kind(build_action)
		if (not queued or reason.is_empty()) and _send_command(command, queued):
			if not queued:
				_sync_building(anchor)
				_cancel_build()
			selected_player = active_player
			selected_engineer = 0
			selected_building = null
		else:
			$HUD/Status.text = "Стройка недоступна" if reason.is_empty() else reason


func _cell_center(cell: Vector2i, width: int) -> Vector3:
	var half := float(width) * 0.5
	return _world(Vector2(cell) + Vector2(half, half))


func _refresh_upgrade_button() -> void:
	var presentation := _upgrade_presentation()
	# Avoid resetting the pressed state between mouse-down and mouse-up.
	if upgrade_button.disabled != presentation["disabled"]:
		upgrade_button.disabled = presentation["disabled"]
	if upgrade_button.text != presentation["text"]:
		upgrade_button.text = presentation["text"]
	if upgrade_button.tooltip_text != presentation["hint"]:
		upgrade_button.tooltip_text = presentation["hint"]


func _upgrade_presentation() -> Dictionary:
	var hotkey: String = preferences.binding_label("upgrade")
	var view := {"disabled": true, "text": "Улучшить [%s]" % hotkey, "hint": "Выбери своё сооружение."}
	if selected_building == null:
		return view
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	if building.get("owner") != active_player:
		return view
	var job := simulation.building_order_info(active_player, anchor, "upgrade_building")
	if not job.has("price"):
		view["hint"] = job["error"]
		return view
	var definition: Dictionary = simulation.content["buildings"][job["building"]]
	var price: Dictionary = job["price"]
	var cost := _upgrade_price_text(price)
	var effects := PackedStringArray()
	for pair: Array in [["upgrade_health", "ХП"], ["upgrade_armor", "брони"], ["upgrade_income", "в секунду"]]:
		if float(definition.get(pair[0], 0.0)) > 0.0:
			effects.append("+%d %s" % [int(definition[pair[0]]), pair[1]])
	if definition.has("damage"):
		effects.append("+16% базового урона и +0,25 клетки к дальности")
		if definition.has("effect"):
			effects.append("+20% к базовой силе эффекта")
			if definition.has("effect_seconds"):
				effects.append("+15% к базовой длительности")
	elif building["kind"] == "watch":
		effects.append("+1 клетка к радиусу обнаружения")
	if building["kind"] == "camp":
		var tier := int(job["level"])
		effects.append("Новый облик: %s" % definition["tiers"][tier])
		effects.append("Базовый доход: %d → %d золота/с" % [definition["income_by_level"][tier - 1], definition["income_by_level"][tier]])
	var duration := float(simulation.upgrade_duration()) / simulation.ticks_per_second
	view["hint"] = "%s · улучшение [%s]\nЦена: %s   ·   %.1f с" % [
		definition["name"], hotkey, cost, duration
	]
	if not effects.is_empty():
		view["hint"] += "\n" + ", ".join(effects)
	if job["building"] == "tower" and int(job["level"]) == 2:
		view["hint"] += "\nУлучшение закрепляет стрелковую ветку."
	view["text"] = "Улучшить [%s] · %s" % [hotkey, cost]
	view["disabled"] = not job["error"].is_empty()
	if view["disabled"]:
		view["hint"] += "\n" + job["error"]
	return view


func _upgrade_price_text(price: Dictionary) -> String:
	var cost := "%d з." % price["gold"]
	if int(price["wood"]) > 0:
		cost += " · %d др." % price["wood"]
	if int(price["crystals"]) > 0:
		cost += " · %d кр." % price["crystals"]
	return cost


func _upgrade_selected() -> void:
	if selected_building == null or not build_action.is_empty():
		return
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	var action := "upgrade_camp" if building.get("kind") == "camp" else "upgrade_building"
	_submit_building_job(action, anchor)


func _submit_building_job(action: String, anchor: Vector2i, key: String = "") -> void:
	var job := simulation.building_order_info(active_player, anchor, action, key)
	if not job["error"].is_empty():
		$HUD/Status.text = job["error"]
		return
	var accepted := _send_command({"type": action, "cell": anchor, "key": key})
	$HUD/Status.text = "Заказ принят" if accepted else "Заказ недоступен"


func _building_mesh(kind: String) -> BoxMesh:
	match kind:
		"gate":
			return gate_mesh
		"tower":
			return tower_mesh
		"camp":
			return camp_mesh
		"tree":
			return tree_mesh
		"shop":
			return shop_mesh
	return extra_meshes.get(kind, wall_mesh)


func _refresh_attacks(alpha: float = 0.0) -> void:
	var phase := simulation.tick + alpha
	for cell: Vector2i in building_bodies:
		var body: StaticBody3D = building_bodies[cell]
		var building: Dictionary = simulation.buildings[cell]
		if not body.visible or not simulation.content["buildings"][building["kind"]].has("damage"):
			continue
		var target: Variant = building.get("shot_target")
		var recoil := 0.0
		if target is Vector2:
			target = _world(target)
			recoil = 1.0 - smoothstep(0.0, 7.0, phase - float(building["last_shot"]))
		SceneDetails.animate_tower(body, target, phase, recoil)
	_refresh_tower_shots(phase)
	attack_mesh.clear_surfaces()
	var segments := PackedVector3Array()
	var hunter: StaticBody3D = bodies.get(2)
	var hit := simulation.hunter_hit
	if hunter != null and hunter.visible and not hit.is_empty():
		var victim: StaticBody3D
		if hit.has("cell"):
			victim = building_bodies.get(hit["cell"])
		elif hit.has("target_worker"):
			victim = worker_bodies.get(hit["target_worker"])
		else:
			victim = bodies.get(hit["target_player"])
		if victim != null and victim.visible:
			segments.append(hunter.position + Vector3.UP * 1.25)
			segments.append(victim.position + Vector3.UP * 0.6)
	if segments.is_empty():
		return
	attack_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for point: Vector3 in segments:
		attack_mesh.surface_add_vertex(point)
	attack_mesh.surface_end()


func _refresh_tower_shots(phase: float) -> void:
	for shot: Dictionary in simulation.tower_shots:
		var id: int = shot["id"]
		if id <= last_tower_shot_id:
			continue
		last_tower_shot_id = id
		var age := (phase - float(shot["tick"])) / simulation.ticks_per_second
		if _hunter_blind() or age > 0.45:
			continue
		var wolf: int = shot["wolf"]
		var victim: StaticBody3D = bodies.get(2) if wolf == 0 else worker_bodies.get(wolf)
		var height := 1.25 if wolf == 0 else 0.56
		var finish := _world(shot["point"]) + Vector3.UP * height
		var source: StaticBody3D = building_bodies.get(shot["cell"])
		if active_player != 2 and not shot["elves"]:
			continue
		if source == null or not source.visible or source.get_meta("kind") != shot["kind"]:
			_show_tower_impact(finish, shot["kind"], id)
			continue
		var muzzle := SceneDetails.tower_muzzle(source)
		var projectile := TowerProjectile.new()
		tower_effects.add_child(projectile)
		if active_player == 2:
			projectile.can_see = _hunter_can_see_projectile
		projectile.arrived.connect(_show_tower_impact.bind(shot["kind"], id), CONNECT_ONE_SHOT)
		projectile.launch(shot["kind"], muzzle, finish, victim, height, age)


func _hunter_can_see_projectile(point: Vector3) -> bool:
	return simulation.hunter_can_see(Vector2(point.x, point.z))


func _show_tower_impact(point: Vector3, kind: String, seed_value: int) -> void:
	if _hunter_blind():
		return
	var impact := HunterImpact.new()
	tower_effects.add_child(impact)
	impact.position = point
	impact.burst(kind, seed_value)


func _refresh_building_bodies() -> void:
	for cell: Vector2i in building_bodies.keys():
		if not simulation.buildings.has(cell):
			_sync_building(cell)
	for cell: Vector2i in simulation.buildings:
		if not building_bodies.has(cell):
			_sync_building(cell)
			if simulation.buildings[cell]["owner"] == active_player:
				ui_sounds.play_effect("build")
		else:
			var node: StaticBody3D = building_bodies[cell]
			var building: Dictionary = simulation.buildings[cell]
			var is_gate: bool = building["kind"] == "gate"
			var gate_changed: bool = is_gate and node.get_meta("gate_open") != building["open"]
			var level_changed := int(node.get_meta("level")) != int(building["level"])
			var specialized: bool = node.get_meta("kind") != building["kind"]
			var rebuild: bool = specialized or (level_changed and (building["kind"] in ["wall", "gate", "watch", "repair", "barracks", "camp", "hunter_camp", "research", "mine", "crystal", "elf_shop"] or simulation.content["buildings"][building["kind"]].has("damage")))
			if building["kind"] == "shop":
				rebuild = rebuild or int(node.get_meta("shop_stage")) != _shop_stage()
			if (specialized or level_changed) and building["owner"] == active_player:
				ui_sounds.play_effect("upgrade")
			if rebuild:
				var keep_selected := node == selected_building
				var opening := float(node.get_meta("gate_opening", 0.0))
				_sync_building(cell)
				node = building_bodies[cell]
				if is_gate:
					SceneDetails.pose_gate(node, opening)
				if keep_selected:
					selected_building = node
			elif level_changed:
				node.set_meta("level", int(building["level"]))
			if is_gate and (gate_changed or rebuild):
				_animate_gate(node, building["open"])
				if gate_changed and node == selected_building and building["owner"] == active_player:
					$HUD/Status.text = "Ворота открыты" if building["open"] else "Ворота закрыты"


func _animate_gate(body: StaticBody3D, opened: bool) -> void:
	body.set_meta("gate_open", opened)
	if body.has_meta("gate_tween"):
		var previous: Tween = body.get_meta("gate_tween")
		if previous.is_valid():
			previous.kill()
	var from := float(body.get_meta("gate_opening"))
	var target := float(opened)
	if is_equal_approx(from, target):
		return
	var tween := body.create_tween()
	body.set_meta("gate_tween", tween)
	var update := func(fraction: float) -> void: SceneDetails.pose_gate(body, fraction)
	tween.tween_method(update, from, target, 0.52 * absf(target - from)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _make_outpost() -> void:
	var center := _world(simulation.outpost_center())
	SceneDetails.make_outpost(self, center, float(simulation.hunter_outpost["healing_radius"]))


func _interact_with_shop(body: StaticBody3D, visit: bool, queued: bool = false) -> bool:
	if not body.has_meta("anchor"):
		return false
	var building := simulation.building_at(body.get_meta("anchor"))
	if building.get("kind") != "shop":
		return false
	var shop: String = building["shop"]
	selected_building = null
	selected_player = 2
	if simulation.shop_in_range(shop) and not (visit and queued):
		trade.open_shop(shop)
		$HUD/Status.text = ""
	elif visit:
		if _send_command({"type": "visit_shop", "shop": shop}, queued):
			$HUD/Status.text = "Лавка в очереди" if queued else ""
		else:
			$HUD/Status.text = "К лавке нет пути"
	else:
		$HUD/Status.text = "%s по лавке, чтобы подойти" % preferences.binding_label("order")
	return true


func _trade_notice(message: String) -> void:
	$HUD/Status.text = message


func _return_to_menu() -> void:
	if online_match:
		get_node("/root/LanSession").leave()
	get_tree().change_scene_to_file("res://view/menu.tscn")


func _refresh_visibility(alpha: float = 0.0) -> void:
	var seconds := (simulation.tick + alpha) / simulation.ticks_per_second
	terrain_view.update_fog(active_player == 2 and simulation.hunt_started(), simulation.hunter_sight)
	minimap.hunter_fog = terrain_view.hunter_fog_texture
	_refresh_memory_bodies()
	for player_id: int in bodies:
		var body: StaticBody3D = bodies[player_id]
		var unit: Unit = simulation.units[player_id]
		var visible_to_player: bool = (player_id == 2 or simulation.hunter_sees_elf(player_id)) if active_player == 2 else (player_id != 2 or simulation.elf_can_see(unit.position))
		_set_body_visibility(body, visible_to_player)
		footprints.sample(unit, Vector2(body.position.x, body.position.z), player_id,
			"troll" if player_id == 2 else "boot", visible_to_player)
		if not visible_to_player and selected_player == player_id:
			selected_player = 0
	for cell: Vector2i in building_bodies:
		var body: StaticBody3D = building_bodies[cell]
		var building: Dictionary = simulation.buildings[cell]
		if body.has_meta("health"):
			var bar: WorldHealth = body.get_meta("health")
			bar.refresh(float(building["health"]), simulation.building_max_health(building),
				body == selected_building, simulation.upgrades.get(cell, {}))
		var visible_to_player: bool = active_player != 2 or building["owner"] == 2 or simulation.hunter_can_see(Vector2(body.position.x, body.position.z))
		_set_body_visibility(body, visible_to_player)
		if visible_to_player and building["kind"] == "mill":
			var offset := posmod(cell.x * 17 + cell.y * 11, 34) * 0.1
			SceneDetails.animate_sawmill(body, seconds + offset)
		elif visible_to_player and building["kind"] == "crystal":
			var quarry: SceneDetails.TradeBuilding = body.get_node("TradeBuilding")
			quarry.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 60) * 0.1)
		elif visible_to_player and building["kind"] == "research":
			var center: SceneDetails.ResearchCenter = body.get_node("ResearchCenter")
			center.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 66) * 0.1, simulation.upgrades.get(cell, {}))
		elif visible_to_player and building["kind"] == "barracks":
			var hall: MeshInstance3D = body.get_meta("barracks_hall")
			hall.set_instance_shader_parameter("training", float(simulation.upgrades.has(cell)))
		elif visible_to_player and building["kind"] == "mine" and int(building["level"]) >= 3:
			var mine: SceneDetails.GoldMine = body.get_node("GoldMine")
			mine.sample(seconds + posmod(cell.x * 17 + cell.y * 11, 61) * 0.1)
		if not visible_to_player and selected_building == body:
			selected_building = null


func _refresh_tree_transparency(delta: float) -> void:
	tree_scan_remaining -= delta
	if tree_scan_remaining <= 0.0:
		tree_scan_remaining = 0.07
		covered_trees.clear()
		if not _hunter_blind():
			_scan_tree_coverage()
		for tree: MeshInstance3D in covered_trees:
			fading_trees[tree] = true
	for tree: Variant in fading_trees.keys():
		if not is_instance_valid(tree) or tree.is_queued_for_deletion():
			fading_trees.erase(tree)
			continue
		var target := 0.78 if covered_trees.has(tree) else 0.0
		tree.transparency = move_toward(tree.transparency, target, delta * 4.8)
		if is_zero_approx(tree.transparency) and target == 0.0:
			fading_trees.erase(tree)


func _scan_tree_coverage() -> void:
	for group: Dictionary in [bodies, worker_bodies, construction_markers]:
		for subject: Node3D in group.values():
			if subject.visible:
				_find_covering_trees(subject.global_position + Vector3.UP * 0.60)
	for body: StaticBody3D in building_bodies.values():
		if body.visible and not body.has_meta("tree_mesh"):
			var roof := body.global_position + Vector3.UP * 0.82
			_find_covering_trees(roof)
			var definition: Dictionary = body.get_meta("definition")
			if int(definition["size"]) >= 2:
				var half := minf(1.3, float(definition["size"]) * 0.33)
				_find_covering_trees(roof + Vector3(half, 0, half))
				_find_covering_trees(roof + Vector3(-half, 0, half))


func _find_covering_trees(subject: Vector3) -> void:
	if not camera.is_position_in_frustum(subject):
		return
	var eye := camera.global_position
	var center := Vector2i(floori(subject.x), floori(subject.z))
	for y: int in range(center.y - 6, center.y + 7):
		for x: int in range(center.x - 6, center.x + 7):
			var body: StaticBody3D = building_bodies.get(Vector2i(x, y))
			if body == null or not body.visible or not body.has_meta("tree_mesh"):
				continue
			var tree: MeshInstance3D = body.get_meta("tree_mesh")
			if not covered_trees.has(tree) and ForestModels.crown_covers(tree, eye, subject):
				covered_trees[tree] = true


func _set_body_visibility(body: StaticBody3D, show_body: bool) -> void:
	body.visible = show_body
	body.collision_layer = 1 if show_body else 0


func _refresh_construction() -> void:
	for player_id: int in construction_markers.keys():
		if not simulation.construction.has(player_id):
			var marker: Node3D = construction_markers[player_id]
			marker.queue_free()
			construction_markers.erase(player_id)
	for player_id: int in simulation.construction:
		var project: Dictionary = simulation.construction[player_id]
		var area: Rect2i = project["area"]
		var center := Rect2(area).get_center()
		var marker: Node3D = construction_markers.get(player_id)
		if marker == null:
			marker = SceneDetails.make_construction_marker(self, Vector2(area.size))
			marker.position = _world(center)
			construction_markers[player_id] = marker
		marker.visible = active_player != 2 or simulation.hunter_can_see(center)
		var elapsed: int = project["elapsed"]
		SceneDetails.update_construction_marker(marker, float(elapsed) / simulation.construction_ticks)


func _refresh_memory_bodies() -> void:
	for cell: Vector2i in remembered_bodies.keys():
		var body: StaticBody3D = remembered_bodies[cell]
		var point := Vector2(body.position.x, body.position.z)
		if active_player != 2 or not simulation.hunter_memory.has(cell) or simulation.hunter_can_see(point):
			body.queue_free()
			remembered_bodies.erase(cell)
	if active_player != 2:
		return
	for cell: Vector2i in simulation.hunter_memory:
		var snapshot: Dictionary = simulation.hunter_memory[cell]
		var point := simulation.hunter_building_point(cell, snapshot["kind"])
		if not remembered_bodies.has(cell) and not simulation.hunter_can_see(point):
			remembered_bodies[cell] = _make_building_body(cell, snapshot, true)


func _refresh_gate_button() -> void:
	var building: Dictionary = {}
	if selected_building != null:
		building = simulation.building_at(selected_building.get_meta("anchor"))
	var available: bool = building.get("kind") == "gate" and building.get("owner") == active_player
	gate_button.disabled = not available
	var title := ("Закрыть ворота" if building["open"] else "Открыть ворота") if available else "Ворота"
	gate_button.text = "%s [%s]" % [title, preferences.binding_label("toggle_gate")]
	gate_button.tooltip_text = gate_button.text if available else "Выбери свои ворота."


func _toggle_selected_gate() -> void:
	if selected_building == null or not build_action.is_empty():
		return
	var anchor: Vector2i = selected_building.get_meta("anchor")
	var building := simulation.building_at(anchor)
	if building.get("kind") != "gate" or building.get("owner") != active_player:
		return
	if not _send_command({"type": "toggle_gate", "cell": anchor}):
		$HUD/Status.text = "Юнит в проходе"


func _open_tactics(mode: String) -> void:
	if spectator or (not selected_squad.is_empty() and selected_player != active_player):
		return
	if mode == "build" and active_player == 2 or mode == "stats" and active_player != 2:
		return
	_cancel_build()
	aimed_ability = ""
	aimed_order = ""
	trade.close_shop()
	var anchor: Vector2i = selected_building.get_meta("anchor") if selected_building != null else Vector2i(-1, -1)
	tactics.open_panel(mode, active_player, anchor)


func _hotkey_ability(event: InputEvent) -> String:
	var family := simulation.ability_set(active_player)
	for id: String in simulation.abilities_for(active_player):
		if preferences.binding_matches(family + ":" + id, event):
			return id
	return ""


func _use_tactic(command: String, option: String) -> void:
	match command:
		"build":
			_begin_build("build:" + option)
		"skills":
			_begin_ability(option, preferences.binding_held("queue"))
		"learn":
			_send_command({"type": "learn", "ability": option})
		"stats", "stat_shop":
			var upgrade := "buy_stat" if command == "stat_shop" else "spend_stat"
			_send_command({"type": upgrade, "stat": option})
		"research", "elf_shop", "engineers", "specialize", "woodcutters", "infantry", "wolves", "champions":
			var action: String = {"elf_shop": "elf_purchase", "engineers": "hire_engineer", "woodcutters": "hire_woodcutter",
				"infantry": "hire_infantry", "wolves": "hire_wolf", "champions": "hire_champion"}.get(command, command)
			_submit_building_job(action, tactics.anchor, option)
	tactics.refresh()


func _selected_fighters() -> PackedInt32Array:
	var fighters := PackedInt32Array()
	for id: int in selected_squad:
		var member: Dictionary = simulation.warband.fighters.get(id, {})
		if member.get("owner") == active_player and member.get("kind") in ["wolf", "infantry"]:
			fighters.append(id)
	return fighters


func _has_combat_selection() -> bool:
	return not spectator and selected_building == null and ((active_player == 2 and selected_player == 2) or not _selected_fighters().is_empty())


func _begin_combat_order(key: String) -> void:
	if not _has_combat_selection() or _hunter_blind():
		return
	_cancel_build()
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = key
	if key == "stop_order":
		_confirm_combat_order(Vector2.ZERO, false)
		return
	var title := "Атака по пути" if key == "attack_move" else "Идти"
	$HUD/Status.text = "%s · %s по земле или миникарте" % [title, preferences.binding_label("select")]


func _confirm_combat_order(point: Vector2, queued: bool) -> void:
	var intent: String = {"attack_move": "attack_move", "move_order": "move", "stop_order": "stop"}[aimed_order]
	aimed_order = ""
	var accepted := false
	if _has_combat_selection():
		var fighters := _selected_fighters()
		if not fighters.is_empty():
			accepted = _send_command({"type": "group_order", "members": fighters, "intent": intent, "target": point}, queued)
		if active_player == 2 and selected_player == 2:
			var action: String = {"move": "move_to", "attack_move": "attack_move", "stop": "cancel_move"}[intent]
			accepted = _send_command({"type": action, "target": point}, queued) or accepted
	$HUD/Status.text = ("В очереди" if queued else "Приказ принят") if accepted else "Приказ недоступен"


func _confirm_minimap_point(point: Vector2) -> bool:
	if aimed_order in ["attack_move", "move_order"]:
		_confirm_combat_order(point, preferences.binding_held("queue"))
		return true
	return _place_ping(point)


func _begin_order(order: String) -> void:
	if order == "repair" and simulation.warband.champions.has(active_player):
		return
	if order == "ping":
		if spectator:
			return
		selecting = false
		selection_box.hide()
	_cancel_build()
	tactics.close_panel()
	aimed_ability = ""
	aimed_order = order
	var hotkey: String = preferences.binding_label("select")
	$HUD/Status.text = "%s по союзному зданию" % hotkey if order == "repair" else "Метка · %s по карте или миникарте" % hotkey


func _begin_ability(key: String, queued: bool = false) -> void:
	var reason := simulation.ability_error(active_player, key)
	if not reason.is_empty() and (not queued or reason not in ["Перезарядка", "Недостаточно маны"]):
		$HUD/Status.text = reason
		return
	_cancel_build()
	aimed_order = ""
	var ability := simulation.ability_definition(active_player, key)
	if ability["target"] == "self":
		_cast_tactic({"type": "cast", "ability": key}, queued)
		return
	tactics.close_panel()
	aimed_ability = key
	$HUD/Status.text = "%s · %s по цели" % [ability["name"], preferences.binding_label("select")]


func _target_tactic(screen: Vector2, queued: bool = false) -> void:
	if aimed_order == "ping" and minimap.visible and minimap.get_global_rect().has_point(screen):
		_place_ping(minimap.world_point_at(screen))
		return
	var point: Variant = terrain_view.ray_point(camera, screen)
	if aimed_order in ["attack_move", "move_order"]:
		if point is Vector3:
			_confirm_combat_order(Vector2(point.x, point.z), queued)
		return
	if aimed_order == "ping":
		if point is Vector3:
			_place_ping(Vector2(point.x, point.z))
		return
	var body := _body_at(screen)
	var command := {"type": aimed_order if not aimed_order.is_empty() else "cast", "ability": aimed_ability}
	if body != null:
		if body.has_meta("anchor"):
			command["cell"] = body.get_meta("anchor")
		elif body.has_meta("worker_id"):
			command["target_worker"] = body.get_meta("worker_id")
		elif body.has_meta("player_id"):
			command["target_player"] = body.get_meta("player_id")
	if point is Vector3:
		command["target"] = Vector2(point.x, point.z)
	if _cast_tactic(command, queued):
		aimed_ability = ""
		aimed_order = ""


func _cast_tactic(command: Dictionary, queued: bool = false) -> bool:
	var ok := _send_command(command, queued)
	$HUD/Status.text = ("В очереди" if queued else "") if ok else "Цель вне дальности или действие недоступно"
	return ok


func _place_ping(point: Vector2) -> bool:
	if aimed_order != "ping":
		return false
	aimed_order = ""
	$HUD/Status.text = "" if _send_command({"type": "ping", "target": point}) else "Метка недоступна"
	return true


func _focus_own_unit() -> void:
	var unit: Unit = simulation.units[active_player]
	if unit.health <= 0.0:
		return
	selecting = false
	selection_box.hide()
	selected_squad.clear()
	selected_building = null
	selected_engineer = 0
	selected_player = active_player
	aimed_order = ""
	aimed_ability = ""
	tactics.close_panel()
	_cancel_build()
	camera.set_focus(unit.position)


func _refresh_game_status() -> void:
	var hunting := simulation.hunt_started()
	$HUD/Phase.visible = not hunting and not _hunter_blind()
	if $HUD/Phase.visible:
		var seconds := ceili(float(simulation.preparation_ticks - simulation.tick) / simulation.ticks_per_second)
		$HUD/Phase.text = "До охоты · %d с" % seconds
	if hunting and not last_hunt_started:
		ui_sounds.play_effect("release")
	var loading: bool = online_match and lan.loading
	$HUD/HunterBlackout.visible = loading or _hunter_blind()
	if loading:
		$HUD/HunterBlackout/Countdown.text = "Ждём загрузки у всех игроков…"
	elif _hunter_blind():
		var seconds := ceili(float(simulation.preparation_ticks - simulation.tick) / simulation.ticks_per_second)
		$HUD/HunterBlackout/Countdown.text = "Охота начнётся через %d с" % seconds
	last_hunt_started = hunting
	$HUD/FocusElf.visible = not spectator and not _hunter_blind()


func _effect_summary(unit: Unit) -> String:
	var labels: Dictionary = {
		"frost": "Холод", "stun": "Оглушение", "poison": "Яд", "burn": "Горение", "hide": "Скрыт",
		"escape": "Побег", "berserk": "Берсерк", "regrowth": "Регенерация",
		"unbroken": "Несокрушимость", "shield": "Щит", "hasten": "Ускорение",
		"tonic": "Настой", "charge": "Рывок", "instinct": "Чутьё", "shaken": "Ослаблен", "shadow": "Невидимость", "tools": "Набор ремонта", "restoration": "Обновление"
	}
	var names := PackedStringArray()
	for key: String in labels:
		if unit.has_effect(key, simulation.tick):
			names.append(labels[key])
	return ", ".join(names) if not names.is_empty() else "Без эффектов"


func _structure_icon(kind: String) -> String:
	return "camp" if kind == "hunter_camp" else kind


func _tower_color(kind: String) -> Color:
	match kind:
		"cannon":
			return Color("#b5a38a")
		"frost":
			return Color("#88d4f0")
		"fire":
			return Color("#ff8c5a")
		"arcane":
			return Color("#b98afa")
		"poison":
			return Color("#9dde57")
	return Color("#eac176")


func _add_health_bar(body: StaticBody3D, width: float, height: float) -> void:
	var new_bar := WorldHealth.new()
	body.add_child(new_bar)
	new_bar.configure(width, height)
	body.set_meta("health", new_bar)


func _update_health_bar(body: StaticBody3D, health: float, maximum: float, selected: bool) -> void:
	var world_bar: WorldHealth = body.get_meta("health")
	world_bar.refresh(health, maximum, selected)


func _refresh_ping_markers(alpha: float) -> void:
	var shown: Dictionary = {}
	if not _hunter_blind():
		for key: Variant in simulation.alerts:
			var alert: Dictionary = simulation.alerts[key]
			if alert["kind"] != "ping" or not simulation.alert_visible(alert, active_player):
				continue
			shown[key] = true
			var marker: Node3D = ping_markers.get(key)
			if marker == null:
				marker = _make_ping_marker()
				ping_markers[key] = marker
			marker.position = _world(alert["point"]) + Vector3.UP * 0.12
			var age := (simulation.tick + alpha - float(alert["from"])) / simulation.ticks_per_second
			var pulse := 0.5 + 0.5 * sin(age * TAU * 1.5)
			marker.get_node("Halo").scale = Vector3(0.92 + pulse * 0.5, 1.0, 0.92 + pulse * 0.5)
			marker.get_node("Beacon").position.y = 1.5 + pulse * 0.45
	for key: Variant in ping_markers.keys():
		if not shown.has(key):
			ping_markers[key].queue_free()
			ping_markers.erase(key)


func _make_ping_marker() -> Node3D:
	var marker := Node3D.new()
	add_child(marker)
	var glow := _material(Color("#90ffd1"), true)
	glow.emission_enabled = true
	glow.emission = Color("#5cffa9")
	glow.emission_energy_multiplier = 1.3
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.81
	ring_mesh.outer_radius = 0.98
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 30
	var halo := _add_mesh(marker, ring_mesh, glow)
	halo.name = "Halo"
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := PrismMesh.new()
	tip.size = Vector3(0.65, 0.90, 0.28)
	var beacon := _add_mesh(marker, tip, glow)
	beacon.name = "Beacon"
	beacon.rotation.z = PI
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return marker


func _refresh_ability_effects() -> void:
	var active: Dictionary = {}
	for event: Dictionary in simulation.ability_effects:
		var point: Vector2 = event["point"]
		if active_player == 2 and int(event["owner"]) != 2 and not simulation.hunter_can_see(point):
			continue
		if active_player != 2 and int(event["owner"]) == 2 and not simulation.elf_can_see(point):
			continue
		var id: int = event["id"]
		active[id] = true
		if not effect_nodes.has(id):
			var hoop := TorusMesh.new()
			hoop.inner_radius = 0.955
			hoop.outer_radius = 1.0
			hoop.rings = 8
			hoop.ring_segments = 32
			var color := Color("#f2b477") if event["key"] in ["strike", "stun", "roar", "quake"] else Color("#8fd8c4")
			var ring_view := _add_mesh(self, hoop, _material(color, true))
			ring_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring_view.position = _world(point) + Vector3.UP * 0.12
			effect_nodes[id] = ring_view
			if id > played_effect_id:
				_play_ability_sound(event["key"])
				played_effect_id = id
		var node: MeshInstance3D = effect_nodes[id]
		var phase := float(simulation.tick - int(event["from"])) / maxi(1, int(event["until"]) - int(event["from"]))
		var radius := lerpf(float(event["radius"]) * 0.24, float(event["radius"]), phase)
		node.scale = Vector3(radius, 1.0, radius)
	for id: int in effect_nodes.keys():
		if not active.has(id):
			effect_nodes[id].queue_free()
			effect_nodes.erase(id)


func _play_ability_sound(key: String) -> void:
	if key != "strike":
		combat_sounds.play_effect("hit" if key in ["stun", "roar", "quake"] else "magic")


func _hunter_blind() -> bool:
	return active_player == 2 and not simulation.hunt_started()


func _refresh_combat_sounds() -> void:
	if active_player == 2 and simulation.hero.level > last_hunter_level:
		ui_sounds.play_effect("level_up")
	last_hunter_level = simulation.hero.level
	if _hunter_blind():
		return
	for event: Dictionary in simulation.combat_audio:
		if int(event["id"]) <= last_combat_audio_id:
			continue
		last_combat_audio_id = int(event["id"])
		var point: Vector2 = event["point"]
		if event["gate_owner"] == active_player or camera.focus.distance_squared_to(point) <= IMPACT_HEARING_RADIUS * IMPACT_HEARING_RADIUS:
			combat_sounds.play_effect(event["key"])
	if simulation.tick != last_tower_audio_tick and not simulation.firing_towers.is_empty():
		var hunter: StaticBody3D = bodies.get(2)
		if hunter != null and hunter.visible:
			combat_sounds.play_effect("tower")
			last_tower_audio_tick = simulation.tick


func _elf_panel_action(key: String) -> void:
	if key in ["hero_skills", "hero_stats"]:
		_open_tactics("skills" if key == "hero_skills" else "stats")
		return
	if key in ["attack_move", "move_order", "stop_order"]:
		_begin_combat_order(key)
		return
	if key == "ping":
		_begin_order("ping")
		return
	if active_player == 2 and key not in ["wolf_menu", "upgrade", "clear_building_queue", "summon_goblins"]:
		return
	match key:
		"build":
			_open_tactics("build")
		"upgrade":
			_upgrade_selected()
		"gate":
			_toggle_selected_gate()
		"research_menu", "shop_menu", "specialize_menu", "engineer_menu", "woodcutter_menu", "infantry_menu", "wolf_menu", "champion_menu":
			var menu: String = {"research_menu": "research", "shop_menu": "elf_shop", "woodcutter_menu": "woodcutters",
				"specialize_menu": "specialize", "engineer_menu": "engineers", "infantry_menu": "infantry",
				"wolf_menu": "wolves", "champion_menu": "champions"}[key]
			_open_tactics(menu)
		"clear_building_queue":
			_clear_selected_queue()
		"summon_goblins":
			if selected_building != null:
				var anchor: Vector2i = selected_building.get_meta("anchor")
				var summoned := _send_command({"type": "summon_goblins", "cell": anchor})
				$HUD/Status.text = "Гоблины выдвинулись к флажку" if summoned else "Нужен свободный выход из крепости"
		"remove":
			_begin_build("remove_wall")
		_:
			_begin_order(key)


func _open_selected_building_menu() -> void:
	if selected_building == null:
		return
	for key: String in ["research_menu", "specialize_menu", "engineer_menu", "infantry_menu", "woodcutter_menu", "wolf_menu", "shop_menu"]:
		if hunter_hud.building_actions[key].visible:
			_elf_panel_action(key)
			return


func _clear_selected_queue() -> void:
	var command: Dictionary
	if selected_building != null:
		command = {"type": "clear_building_queue", "cell": selected_building.get_meta("anchor")}
	elif selected_player == active_player:
		command = {"type": "cancel_move"}
	else:
		return
	if _send_command(command):
		$HUD/Status.text = "Очередь очищена"


func _refresh_income_popups(alpha: float) -> void:
	var active: Dictionary = {}
	var duration := float(simulation.income_pop_ticks())
	for award: Dictionary in simulation.gold_income_events:
		var cell: Vector2i = award["cell"]
		var body: StaticBody3D = building_bodies.get(cell)
		if body == null or not body.visible:
			continue
		var earned_tick := int(award["tick"])
		var age := clampf((simulation.tick - earned_tick + alpha) / duration, 0.0, 1.0)
		var id := Vector3i(cell.x, cell.y, earned_tick)
		active[id] = true
		var label: Label3D = income_popups.get(id)
		if label == null:
			label = Label3D.new()
			var resource: String = award.get("resource", "gold")
			var suffix: String = {"wood": " др.", "crystals": " кр."}.get(resource, "")
			label.text = "+%d%s" % [int(award["amount"]), suffix]
			label.font_size = 36
			label.pixel_size = 0.009
			label.outline_size = 10
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			add_child(label)
			income_popups[id] = label
		var health_bar: WorldHealth = body.get_meta("health")
		var drift := float(posmod(earned_tick, 5) - 2) * 0.055
		label.position = body.position + Vector3(drift, health_bar.position.y + 0.10 + age * 0.85, 0.0)
		var fade := 1.0 - smoothstep(0.2, 1.0, age)
		var resource: String = award.get("resource", "gold")
		var tint: Color = {"wood": Color("#dcb082"), "crystals": Color("#a3d9ff")}.get(resource, Color("#ffe173"))
		tint.a = fade
		label.modulate = tint
		label.outline_modulate = Color(0.19, 0.14, 0.07, fade)
	for id: Vector3i in income_popups.keys():
		if not active.has(id):
			income_popups[id].queue_free()
			income_popups.erase(id)


func _refresh_damage_popups(alpha: float) -> void:
	var shown: Dictionary = {}
	var now := Time.get_ticks_msec()
	var viewer := "troll" if active_player == 2 else "elves"
	if not _hunter_blind():
		for event: Dictionary in simulation.damage_events:
			if not event[viewer]:
				continue
			var target: Variant = event["target"]
			var body: StaticBody3D
			if target is Vector2i:
				body = building_bodies.get(target)
			elif target.begins_with("unit:"):
				body = bodies.get(int(target.get_slice(":", 1)))
			else:
				body = worker_bodies.get(int(target.get_slice(":", 1)))
			if body != null and not body.visible:
				continue
			var id: int = event["id"]
			var popup: Dictionary = damage_popups.get(id, {})
			var elapsed := (simulation.tick - int(event["tick"]) + alpha) / simulation.ticks_per_second
			var age := maxf(elapsed, (now - int(popup.get("started", now))) / 1000.0) / 0.9
			if popup.is_empty():
				if age >= 1.0:
					continue
				var number := Label3D.new()
				number.font_size = 42
				number.pixel_size = 0.01
				number.outline_size = 10
				number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				number.no_depth_test = true
				add_child(number)
				popup = {"label": number, "started": now}
				damage_popups[id] = popup
			shown[id] = true
			var label: Label3D = popup["label"]
			label.visible = age < 1.0
			if not label.visible:
				continue
			var amount := float(event["amount"])
			var text := "−" + ("%.1f" % amount).trim_suffix(".0") if amount >= 0.05 else "<0.1"
			if label.text != text:
				label.text = text
			var height := 1.75
			if body != null and body.has_meta("health"):
				var health: WorldHealth = body.get_meta("health")
				height = health.position.y + 0.35
			elif target is Vector2i:
				height = _building_mesh(event["kind"]).size.y + 0.45
			elif target == "unit:2":
				height = 3.1
			var drift := float(posmod(id, 7) - 3) * 0.11
			label.position = _world(event["point"]) + Vector3(drift, height + age * 1.0, 0.0)
			var fade := 1.0 - smoothstep(0.35, 1.0, age)
			var tint := Color("#ffc276") if event["periodic"] else Color("#ff8c76")
			tint.a = fade
			label.modulate = tint
			label.outline_modulate = Color(0.17, 0.04, 0.035, fade)
	for id: int in damage_popups.keys():
		if not shown.has(id):
			damage_popups[id]["label"].queue_free()
			damage_popups.erase(id)


func _refresh_hunter_impacts() -> void:
	var viewer := "troll" if active_player == 2 else "elves"
	var hunter: StaticBody3D = bodies.get(2)
	for event: Dictionary in simulation.damage_events:
		var id: int = event["id"]
		if id <= last_impact_id:
			continue
		last_impact_id = id
		var kind: String = event.get("impact", "")
		if kind != "melee" or not event[viewer] or _hunter_blind():
			continue
		if hunter != null and not hunter.visible:
			continue
		if simulation.tick - int(event["tick"]) > simulation.ticks_per_second / 2.0:
			continue
		var impact := HunterImpact.new()
		add_child(impact)
		impact.position = _world(event["point"]) + Vector3.UP * 1.25
		impact.burst(kind, id)


func _send_command(command: Dictionary, queued: bool = false) -> bool:
	if queued:
		command["queued"] = true
	var accepted: bool
	if online_match:
		accepted = get_node("/root/LanSession").issue(command)
	else:
		accepted = simulation.apply_command(active_player, command)
	if accepted:
		match command.get("type"):
			"toggle_gate":
				ui_sounds.play_effect("gate")
			"move_to", "attack_move", "group_order", "attack", "gather_wood", "repair", "visit_shop", "build_structure", "place_wall", "build_camp", "build_gate", "build_tower":
				ui_sounds.play_effect("command")
	return accepted


func _send_hunter_command(command: Dictionary) -> bool:
	return _send_command(command) if active_player == 2 else false


func _network_started(map_name: String) -> void:
	var notice := "Карта по итогам голосования · %s" % map_name
	$HUD/Status.text = notice
	await get_tree().create_timer(3.0).timeout
	if $HUD/Status.text == notice:
		$HUD/Status.text = ""


func _network_closed(message: String) -> void:
	$HUD/Status.text = message
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	online_match = false
	get_tree().change_scene_to_file.call_deferred("res://view/menu.tscn")


func _network_rejected() -> void:
	$HUD/Status.text = "Приказ отклонён"
