extends Control

const MatchState = preload("res://simulation/match_state.gd")
const RtsCamera = preload("res://view/rts_camera.gd")
const PlayerColors := preload("res://data/player_colors.gd")

const FRAME := Color("#947342")
const BIOME_INKS := {
	"woodland": [Color("#193b32"), Color("#688043"), Color("#ae9365")],
	"moor": [Color("#393c2c"), Color("#8b814e"), Color("#b09a72")],
	"alpine": [Color("#344a52"), Color("#a3b8b2"), Color("#a09988")],
}
const TROLL := Color("#fa9461")

var simulation: MatchState
var elf_colors: Dictionary
var camera: RtsCamera
var player: int = 1
var dragging: bool = false
var confirm_point: Callable
var relief: ImageTexture
var hunter_fog: ImageTexture
@onready var bindings: Node = get_node("/root/PlayerSettings")


func configure(state: MatchState, map_camera: RtsCamera, colors: Dictionary = {}) -> void:
	simulation = state
	camera = map_camera
	elf_colors = colors
	relief = _bake_relief()


# The relief is baked once from terrain alone. Actors, trees and fog stay live.
func _bake_relief() -> ImageTexture:
	var pixels := simulation.size * 2
	var image := Image.create_empty(pixels, pixels, false, Image.FORMAT_RGB8)
	var elevations := PackedFloat32Array()
	elevations.resize(pixels * pixels)
	for y in range(pixels):
		for x in range(pixels):
			var world := (Vector2(x,y) + Vector2(0.5,0.5)) * 0.5
			elevations[y*pixels+x] = simulation.terrain.elevation(world)
	var palette: Array = BIOME_INKS.get(simulation.biome, BIOME_INKS["woodland"])
	var low: Color = palette[0]
	var high: Color = palette[1]
	var trail: Color = palette[2]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.083
	for y in range(pixels):
		var row := y * pixels
		var north := maxi(0,y-1) * pixels
		for x in range(pixels):
			var h := elevations[row+x]
			var grade := elevations[north+x] + elevations[row+maxi(0,x-1)] - 2.0*h
			var color := low.lerp(high,smoothstep(0.25,simulation.terrain.height,h))
			if simulation.terrain.ramp_cells.has(Vector2i(x >> 1,y >> 1)):
				color = color.lerp(trail,0.53)
			var light := clampf(1.0 - grade*0.36 + noise.get_noise_2d(x,y)*0.46,0.56,1.42)
			image.set_pixel(x,y,Color(color.r*light,color.g*light,color.b*light))
	return ImageTexture.create_from_image(image)


func refresh(active_player: int) -> void:
	player = active_player
	queue_redraw()


func _draw() -> void:
	if simulation == null:
		return
	var area := _area()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#221b12"))
	draw_texture_rect(relief, area, false)

	if player != 2:
		_draw_unexplored()
	elif hunter_fog != null:
		draw_texture_rect(hunter_fog, area, false)
	var scale_factor := area.size.x / float(simulation.size)
	draw_arc(_pixel(simulation.outpost_center()), float(simulation.hunter_outpost["healing_radius"]) * scale_factor, 0, TAU, 24, Color("#a6d9af"), 1.2, true)
	for cell: Vector2i in simulation.buildings:
		var building: Dictionary = simulation.buildings[cell]
		var point := simulation.hunter_building_point(cell, building["kind"])
		if player == 2 and building["owner"] != 2 and not simulation.hunter_can_see(point):
			continue
		if player != 2 and building["kind"] == "tree":
			if not simulation.elf_explored.has(Vector2i(point / float(simulation.elf_fog_cell_size()))):
				continue
		_mark_building(point, building)
	if player == 2:
		for cell: Vector2i in simulation.hunter_memory:
			var snapshot: Dictionary = simulation.hunter_memory[cell]
			var point := simulation.hunter_building_point(cell, snapshot["kind"])
			if not simulation.hunter_can_see(point):
				_mark_building(point, snapshot, true)

	for worker: Dictionary in simulation.forestry.workers.values():
		var lumberjack: RefCounted = worker["unit"]
		if (player == 2 and simulation.hunter_can_see(lumberjack.position)) or worker["owner"] == player:
			draw_circle(_pixel(lumberjack.position), 1.5, Color("#d4aa71"))
	for member: Dictionary in simulation.engineers.crew.values():
		var engineer: RefCounted = member["unit"]
		if (player == 2 and simulation.hunter_can_see(engineer.position)) or member["owner"] == player:
			draw_circle(_pixel(engineer.position), 1.7, Color("#d4d4bc"))
	for member: Dictionary in simulation.warband.fighters.values():
		var fighter: RefCounted = member["unit"]
		var troll_team: bool = member["owner"] == 2
		if (player == 2 and (troll_team or simulation.hunter_can_see(fighter.position))) or (player != 2 and (not troll_team or simulation.elf_can_see(fighter.position))):
			draw_circle(_pixel(fighter.position), 2.4 if member["kind"] == "goblin_wave" else 1.8, TROLL if troll_team else PlayerColors.color(elf_colors.get(member["owner"], "")))
	for id: int in simulation.units:
		var unit: RefCounted = simulation.units[id]
		if unit.health <= 0.0:
			continue
		if player == 2 and id != 2 and not simulation.hunter_sees_elf(id):
			continue
		if player != 2 and id == 2 and not simulation.elf_can_see(unit.position):
			continue
		var point := _pixel(unit.position)
		draw_circle(point, 4.0 if id == player else 3.2, Color("#122126"), true, -1.0, true)
		draw_circle(point, 2.7 if id == player else 2.0, TROLL if id == 2 else PlayerColors.color(elf_colors.get(id, "")), true, -1.0, true)
	_draw_camera()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.010)
	for alert: Dictionary in simulation.alerts.values():
		if not simulation.alert_visible(alert, player):
			continue
		var point := _pixel(alert["point"])
		if alert["kind"] == "attack":
			var red := Color("#ff3039")
			draw_circle(point, 3.5 + pulse * 2.5, Color(red, 0.35 + pulse * 0.65), true, -1.0, true)
			draw_arc(point, 5.5 + pulse * 3.0, 0, TAU, 22, Color(red, 0.40 + pulse * 0.50), 1.7, true)
		else:
			var mint := Color("#9cffd7")
			draw_circle(point, 2.9, Color("#d6ffed"), true, -1.0, true)
			draw_arc(point, 5.0 + pulse * 5.0, 0, TAU, 26, Color(mint, 0.96 - pulse * 0.31), 2.1, true)
			draw_arc(point, 3.5, 0, TAU, 22, mint, 1.5, true)
	draw_rect(area, FRAME, false, 1.0)


func _mark_building(point: Vector2, building: Dictionary, remembered: bool = false) -> void:
	var kind: String = building["kind"]
	var color := Color("#c7c7a6")
	var width := 3.0
	match kind:
		"shop":
			color = Color(simulation.hunter_outpost["shops"][building["shop"]]["color"])
		"tree":
			var crown := _pixel(point)
			draw_circle(crown, 2.4, Color("#243934") if remembered else Color("#20382b"), true, -1.0, true)
			draw_circle(crown - Vector2(0.5,0.7), 1.6, Color("#526459") if remembered else Color("#779257"), true, -1.0, true)
			return
		"camp":
			color = PlayerColors.color(elf_colors.get(building["owner"], ""))
			width = 4.8
		"hunter_camp":
			color = TROLL
			width = 5.4
		"gate":
			color = Color("#d9ad73") if not building["open"] else Color("#a2c4ac")
	if remembered:
		color = color.lerp(Color("#667783"), 0.62)
	draw_rect(Rect2(_pixel(point) - Vector2.ONE * width * 0.5, Vector2.ONE * width), color)


func _draw_camera() -> void:
	var viewport := get_viewport_rect()
	var screen_corners: Array[Vector2] = [
		viewport.position, Vector2(viewport.end.x, viewport.position.y),
		viewport.end, Vector2(viewport.position.x, viewport.end.y)
	]
	var outline := PackedVector2Array()
	for corner: Vector2 in screen_corners:
		var point: Variant = camera.ground_at(corner)
		if point is Vector3:
			var world := Vector2(point.x, point.z).clamp(Vector2.ZERO, Vector2.ONE * simulation.size)
			outline.append(_pixel(world))
	if outline.size() == 4:
		outline.append(outline[0])
		draw_polyline(outline, Color("#e9ecdd"), 1.0, true)


func _area() -> Rect2:
	return Rect2(Vector2(5, 5), size - Vector2(10, 10))


func _pixel(world: Vector2) -> Vector2:
	var area := _area()
	return area.position + world / float(simulation.size) * area.size


func _map_rect(world_rect: Rect2) -> Rect2:
	var scale_factor := _area().size / float(simulation.size)
	return Rect2(_pixel(world_rect.position), world_rect.size * scale_factor)


func _gui_input(event: InputEvent) -> void:
	if simulation == null:
		return
	if event is InputEventMouseButton and bindings.binding_matches("select", event):
		dragging = event.pressed
		if dragging and confirm_point.is_valid() and confirm_point.call(_world_point(event.position)):
			dragging = false
		if dragging:
			_recenter(event.position)
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		_recenter(event.position)
		accept_event()


func _recenter(point: Vector2) -> void:
	camera.set_focus(_world_point(point))
	queue_redraw()


func world_point_at(screen: Vector2) -> Vector2:
	return _world_point(get_global_transform_with_canvas().affine_inverse() * screen)


func _world_point(point: Vector2) -> Vector2:
	var area := _area()
	var relative := ((point - area.position) / area.size).clamp(Vector2.ZERO, Vector2.ONE)
	return relative * (float(simulation.size) - 0.01)


func _draw_unexplored() -> void:
	var step := simulation.elf_fog_cell_size()
	var count := ceili(float(simulation.size) / step)
	for z: int in range(count):
		var start := -1
		for x: int in range(count + 1):
			var hidden := x < count and not simulation.elf_explored.has(Vector2i(x, z))
			if hidden and start < 0:
				start = x
			elif not hidden and start >= 0:
				var rect := Rect2(start * step, z * step, (x - start) * step, step)
				draw_rect(_map_rect(rect), Color(0.025, 0.055, 0.066, 0.55))
				start = -1
