extends RefCounted

const Art := preload("res://view/faction_art.gd")
const HumanMenu := preload("res://view/human_menu.gd")
const RtsIcon := preload("res://view/rts_icon.gd")
# Artwork coordinates are shared by both reference sheets, including the transparent crests.
const SELECTION := Vector2(414,204)
const FRAME_BASELINES := [530.0,544.0]
const GOLD := Color("#f4d18c")
const HUMAN_COMMANDS := {"hasten":6, "hide":14, "escape":7, "teleport":3, "shield":2, "emergency":5}
const TROLL_COMMANDS := {"strike":3, "berserk":4, "shadow":5, "quake":7}

var game
var frame := TextureRect.new()
var rail := Control.new()
var rail_buttons: Array[Button] = []
var badge := Label.new()
var faction := -1
var viewport_size := Vector2.ZERO
var zoom := 1.0
var origin := Vector2.ZERO
var header_face := SystemFont.new()
var queue_layout := -1


func configure(match_view) -> void:
	game = match_view
	header_face.font_names = PackedStringArray(["Georgia","Liberation Serif","DejaVu Serif"])
	header_face.font_weight = 700
	var hud: CanvasLayer = game.get_node("HUD")
	frame.name = "FactionFrame"
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(frame)
	hud.move_child(frame,hud.get_node("Dock").get_index())
	rail.name = "MapCommands"
	hud.add_child(rail)
	hud.move_child(rail,hud.get_node("HunterBlackout").get_index())
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for panel: Control in [hud.get_node("Dock"),game.selection_card,game.hunter_hud,game.trade,game.elf_bag_row]:
		panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for path in ["Row","Row/Details"]:
		game.selection_card.get_node(path).mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.health_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.portrait.framed = false
	game.portrait.portrait_window = true
	# The faction frame clips every selection at its painted inner edge.
	game.portrait.z_index = -1
	badge.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.selection_card.get_node("Row").add_child(badge)
	_lettering(badge,40)
	_lettering(game.info,42)
	game.info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lettering(game.health_value,29)
	_lettering(game.vitals.get_node("ManaText"),29)
	game.vitals.get_node("Level").hide()
	game.vitals.get_node("ManaIcon").show()
	for row: Control in [game.health_row,game.vitals]:
		var rim := Panel.new()
		rim.name = "Bezel"
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var steel := StyleBoxFlat.new()
		steel.bg_color = Color("#171518")
		steel.border_color = Color("#9c845b")
		steel.set_border_width_all(2)
		steel.set_corner_radius_all(4)
		rim.add_theme_stylebox_override("panel",steel)
		row.add_child(rim)
		row.move_child(rim,0)
		var bar: ProgressBar = row.get_node("Bar" if row == game.health_row else "Mana")
		bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
		bar.custom_minimum_size = Vector2.ZERO
	game.vitals.get_node("Mana").add_theme_stylebox_override("fill",Art.frame(Art.MANA))
	var text: Label = game.selection_stats
	text.add_theme_font_size_override("font_size",22)
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	game.elf_bag_row.get_node("Contents/Title").hide()
	game.trade.bag_title.hide()
	for slot in game.trade.bag_slots:
		slot.dock_slot = true
		slot.custom_minimum_size = Vector2(69,69)
		slot._apply_style()
	var troll_slots: GridContainer = game.trade.bag_slots[0].get_parent()
	troll_slots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	troll_slots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	game.trade.get_child(0).alignment = BoxContainer.ALIGNMENT_CENTER
	var human_slots: GridContainer = game.elf_bag_row.get_node("Contents/Slots")
	human_slots.add_theme_constant_override("h_separation",4)
	human_slots.add_theme_constant_override("v_separation",4)
	for slot: Button in human_slots.get_children():
		slot.custom_minimum_size = Vector2(90,90)
		Art.slot_button(slot,0)
	var commands = game.hunter_hud
	_lettering(commands.heading,31)
	commands.heading.custom_minimum_size.y = 42
	commands.heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	commands.combat_grid.columns = 4
	commands.combat_grid.move_child(commands.combat_cells["attack_move"]["button"],1)
	for grid: GridContainer in [commands.combat_grid,commands.hunter_grid,commands.elf_grid,commands.champion_grid]:
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation",10)
		grid.add_theme_constant_override("v_separation",9)
		for button: Button in grid.get_children():
			_size_cell(button,94)
	for key: String in commands.building_actions:
		var button: Button = commands.building_actions[key]
		button.custom_minimum_size.y = 34
		button.add_theme_font_size_override("font_size",23)
		if game.active_player != 2:
			HumanMenu.button(button, key)
			button.custom_minimum_size.y = 48
			button.add_theme_font_size_override("font_size", 21)
	if game.active_player != 2:
		var menu_theme := HumanMenu.theme()
		game.tactics.theme = menu_theme
		game.hunter_hud.theme = menu_theme
		hud.get_node("Result").add_theme_stylebox_override("panel", HumanMenu.plate("panel"))
		HumanMenu.button(hud.get_node("Result/Content/Menu"))
		var menu := hud.get_node("MatchMenu/Center/Card") as PanelContainer
		menu.add_theme_stylebox_override("panel", HumanMenu.plate("panel"))
		HumanMenu.button(hud.get_node("MenuButton"))
		for child in menu.get_node("Content").get_children():
			if child is Button:
				HumanMenu.button(child)
	commands.actions["remove"]["button"].reparent(rail,false)
	commands.actions["ping"]["button"].reparent(rail,false)
	commands.combat_cells["hero_stats"]["button"].reparent(rail,false)
	for description: String in ["Выбрать своего персонажа","Навести камеру на выделение","Очистить очередь"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.tooltip_text = description
		rail.add_child(button)
		rail_buttons.append(button)
	rail_buttons[0].pressed.connect(game._focus_own_unit)
	rail_buttons[1].pressed.connect(_center_selection)
	rail_buttons[2].pressed.connect(game._clear_selected_queue)
	var focus: Button = hud.get_node("FocusElf")
	focus.get_node("Portrait").hide()
	# First refresh fits the dock after inactive command grids have been hidden.


func _lettering(label: Label, pixels: int) -> void:
	label.add_theme_font_override("font",header_face)
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",GOLD)
	label.add_theme_color_override("font_outline_color",Color("#160f0b"))
	label.add_theme_constant_override("outline_size",3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _center_selection() -> void:
	if game.selected_building != null:
		var cell: Vector2i = game.selected_building.get_meta("anchor")
		var building: Dictionary = game.simulation.building_at(cell)
		game.camera.set_focus(game.simulation.hunter_building_point(cell,building["kind"]))
	elif not game.selected_squad.is_empty():
		var member: Dictionary = game.simulation.crew_member(game.selected_squad[0])
		if not member.is_empty():
			game.camera.set_focus(member["unit"].position)
	elif game.selected_engineer != 0 and game.simulation.engineers.crew.has(game.selected_engineer):
		game.camera.set_focus(game.simulation.engineers.crew[game.selected_engineer]["unit"].position)
	elif game.selected_player != 0:
		game.camera.set_focus(game.simulation.units[game.selected_player].position)


func _size_cell(button: Button, side: int) -> void:
	button.custom_minimum_size = Vector2.ONE*side
	var icon: Control = button.get_child(0)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 2
	icon.offset_top = 2
	icon.offset_right = -2
	icon.offset_bottom = -2
	var key: Label = button.get_child(1)
	key.position = Vector2(6,1)
	key.add_theme_font_size_override("font_size",19 if side>60 else 14)
	var rank_label: Label = button.get_child(2)
	rank_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rank_label.offset_right = -6
	rank_label.offset_bottom = -2
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	rank_label.add_theme_font_size_override("font_size",18)
	for label in [key,rank_label]:
		label.add_theme_color_override("font_outline_color",Color.BLACK)
		label.add_theme_constant_override("outline_size",4)


func _local(control: Control, rect: Rect2) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	# In 4.8 changing size can move a Control according to its grow direction.
	control.size = rect.size
	control.position = rect.position


func _on_screen(control: Control, rect: Rect2) -> void:
	_local(control,Rect2(origin+rect.position*zoom,rect.size))
	control.scale = Vector2.ONE * zoom


func _inside_card(control: Control, rect: Rect2) -> void:
	_local(control,Rect2(rect.position - SELECTION,rect.size))


func fit() -> void:
	var visible_size: Vector2 = game.get_viewport().get_visible_rect().size
	var role := int(game.active_player == 2)
	if role == faction and viewport_size == visible_size:
		return
	faction = role
	viewport_size = visible_size
	var troll := role == 1
	zoom = minf(visible_size.x / 2172.0, visible_size.y / 1200.0)
	origin = Vector2((visible_size.x - 2172.0*zoom)*0.5,visible_size.y-FRAME_BASELINES[role]*zoom)
	_on_screen(frame,Rect2(0,38,2172,608))
	frame.texture = Art.FRAMES[role]
	_on_screen(game.get_node("HUD/Dock"),Rect2(0,207,2172,FRAME_BASELINES[role]-207.0))
	_on_screen(game.minimap,Rect2(63,219 if troll else 209,254 if troll else 264,277 if troll else 289))
	var focus: Button = game.get_node("HUD/FocusElf")
	_on_screen(focus,Rect2(16,16,92,92))
	_skin_button(focus,9)
	_on_screen(game.selection_card,Rect2(SELECTION,Vector2(755,309)))
	_local(game.selection_card.get_node("Row/Details"),Rect2(0,0,755,309))
	_inside_card(game.portrait,Rect2(424,218,244,279))
	_inside_card(badge,Rect2(514,470 if troll else 448,67,61))
	_inside_card(game.info,Rect2(680,221 if troll else 215,472,62))
	_local(game.health_row,Rect2(0,0,755,309))
	_local(game.vitals,Rect2(0,0,755,309))
	var h := 311 if troll else 305
	var m := 367 if troll else 360
	for pair: Array in [[game.health_row,h,"Bar","Value","Heart","health"],[game.vitals,m,"Mana","ManaText","ManaIcon","mana"]]:
		var y: int = pair[1]
		var row: Control = pair[0]
		_inside_card(row.get_node("Bezel"),Rect2(749,y+3,395,42))
		_inside_card(row.get_node(pair[2]),Rect2(753,y+7,387,34))
		_inside_card(row.get_node(pair[3]),Rect2(751,y+2,391,43))
		_inside_card(row.get_node(pair[4]),Rect2(692,y-2,49,50))
		row.get_node(pair[4]).artwork = Art.STAT_ICONS[pair[5]]
	game.health_bar.add_theme_stylebox_override("fill",Art.frame(Art.HEALTH[role]))
	_inside_card(game.vitals.get_node("XP"),Rect2(756,489,380,5))
	var stats_grid: HBoxContainer = game.hunter_hud.stats_grid
	_inside_card(stats_grid,Rect2(690,425 if troll else 419,454,56))
	stats_grid.add_theme_constant_override("separation",5)
	for key: String in game.hunter_hud.stats:
		var stat: Dictionary = game.hunter_hud.stats[key]
		var tile: PanelContainer = stat["tile"]
		var stat_frame := Art.frame(Art.tile(role,8))
		for edge: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			stat_frame.set_texture_margin(edge,6)
			stat_frame.set_content_margin(edge,1)
		tile.add_theme_stylebox_override("panel",stat_frame)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var group: HBoxContainer = tile.get_child(0)
		group.alignment = BoxContainer.ALIGNMENT_CENTER
		var symbol: Control = group.get_child(0)
		symbol.custom_minimum_size = Vector2.ONE*(31 if troll else 43)
		symbol.artwork = Art.STAT_ICONS[key]
		_lettering(stat["value"],24 if troll else 32)
	_on_screen(game.elf_bag_row,Rect2(1296,282,285,188))
	_on_screen(game.trade,Rect2(1300,287,288,191))
	_on_screen(game.hunter_hud,Rect2(1630,220,471 if troll else 445,268))
	_on_screen(rail,Rect2(331 if troll else 337,219 if troll else 208,62,282))
	_skin_actions(troll)
	var shop: Control = game.trade.shop_panel
	shop.offset_bottom = origin.y + 178.0*zoom - visible_size.y - 5.0
	shop.offset_top = shop.offset_bottom
	queue_layout = -1


func _skin_button(button: Button, tile_index: int, artwork: Texture2D = null) -> void:
	var image := artwork if artwork != null else Art.tile(faction,tile_index)
	button.add_theme_stylebox_override("normal",Art.frame(image))
	button.add_theme_stylebox_override("disabled",Art.frame(image,Color("#887e70")))
	button.add_theme_stylebox_override("hover",Art.frame(image,Color(1.34,1.22,1.08)))
	button.add_theme_stylebox_override("pressed",Art.frame(image,Color("#b09a80")))


func _skin_actions(troll: bool) -> void:
	var hud = game.hunter_hud
	var cells: Dictionary = hud.abilities if troll else hud.elf_abilities
	var glyphs := TROLL_COMMANDS if troll else HUMAN_COMMANDS
	for key: String in cells:
		_paint_cell(cells[key],glyphs[key])
	for key: String in hud.champion_abilities:
		_paint_cell(hud.champion_abilities[key],{"stun":6,"gate_shield":2,"teleport":3}[key])
	for key: String in hud.combat_cells:
		_paint_cell(hud.combat_cells[key],{"move_order":0,"attack_move":1,"stop_order":2,"hero_skills":6,"hero_stats":12}[key])
	for key: String in hud.actions:
		_paint_cell(hud.actions[key],{"build":0,"repair":4,"remove":12,"ping":13}[key])
	if not troll:
		hud.actions["build"]["icon"].artwork = RtsIcon.roster_image("build")
		hud.actions["repair"]["icon"].artwork = RtsIcon.roster_image("mend")
	var buttons: Array = [rail_buttons[0],rail_buttons[1],hud.actions["remove"]["button"],
		hud.combat_cells["hero_stats"]["button"],hud.actions["ping"]["button"],rail_buttons[2]]
	for i in range(buttons.size()):
		var row: int = [0,1,2,2,3,4][i]
		var button: Button = buttons[i]
		var side := 52
		if button.get_child_count()>0:
			_size_cell(button,side)
		_local(button,Rect2(2,2+row*55,54,side))
		var demolish: bool = not troll and button == hud.actions["remove"]["button"]
		_skin_button(button,10+row, RtsIcon.roster_image("demolish") if demolish else null)
		if button.get_child_count()>0:
			button.get_child(0).hide()


func _paint_cell(cell: Dictionary, tile_index: int) -> void:
	var button: Button = cell["button"]
	var icon: Control = cell["icon"]
	Art.slot_button(button,faction)
	icon.artwork = Art.tile(faction,tile_index) if tile_index >= 0 else null


func refresh() -> void:
	fit()
	var building: bool = game.selected_building != null
	var player: bool = game.vitals.visible
	var queue: bool = game.building_queue.visible
	var layout := 2 if queue else (1 if player else 0)
	if layout != queue_layout:
		queue_layout = layout
		var text: Label = game.selection_stats
		_inside_card(text,Rect2(680,278,474,30) if player else Rect2(682,356,471,44 if queue else 129))
		text.max_lines_visible = 1 if player or queue else 5
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if player else HORIZONTAL_ALIGNMENT_LEFT
		_inside_card(game.building_queue,Rect2(685,403,461,91))
		var stat_y := 427 if faction == 1 else 421
		_inside_card(game.hunter_hud.stats_grid,Rect2(690,stat_y if player else 264,454,53 if player else 38))
	game.selection_stats.tooltip_text = game.selection_stats.text
	var progress: ProgressBar = game.vitals.get_node("XP")
	badge.text = game.vitals.get_node("Level").text.trim_prefix("Ур. ") if player else ""
	badge.tooltip_text = progress.tooltip_text if player and game.selected_player == 2 else ""
	if building:
		var cell: Vector2i = game.selected_building.get_meta("anchor")
		badge.text = str(game.simulation.building_at(cell).get("level",1))
	rail.visible = not game.spectator and game.simulation.winner.is_empty()
	var hud = game.hunter_hud
	hud.actions["remove"]["button"].visible = hud.elf_grid.visible
	hud.actions["ping"]["button"].visible = rail.visible
	hud.combat_cells["hero_stats"]["button"].visible = faction == 1 and game.selected_player == 2
	rail_buttons[2].disabled = not game.building_queue.visible if building else game.selected_player != game.active_player
