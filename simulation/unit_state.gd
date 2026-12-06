extends RefCounted

var definition: Dictionary
var size: int
var speed: float
var health: float
var anchor: Vector2i
var position: Vector2
var previous_position: Vector2
var path: Array[Vector2i] = []
var blocked_ticks := 0
var march_target := Vector2.INF
var march_interrupted := false
var is_builder := false
var is_woodcutter := false


func set_march(target := Vector2.INF) -> void:
	march_target = target
	march_interrupted = false


func center(cell: Vector2i) -> Vector2:
	var half := float(size) * 0.5
	return Vector2(cell) + Vector2(half, half)
var destination := Vector2i(-1, -1)

var mana: float = 0.0
var effects: Dictionary = {}
var cooldowns: Dictionary = {}


func travel_footprint() -> Rect2i:
	var footprint := Rect2i(anchor, Vector2i.ONE * size)
	if position != center(anchor) and not path.is_empty():
		# Reserve the adjacent cells a diagonal step sweeps through as well as the destination.
		return footprint.merge(Rect2i(path[0], footprint.size))
	return footprint


func effect(key: String, tick: int) -> float:
	var entry: Dictionary = effects.get(key, {})
	return float(entry.get("power", 0.0)) if int(entry.get("until", 0)) > tick else 0.0


func has_effect(key: String, tick: int) -> bool:
	return int(effects.get(key, {}).get("until", 0)) > tick


func apply_effect(key: String, power: float, until: int) -> void:
	effects[key] = {"power": power, "until": until}
