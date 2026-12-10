extends Node3D

const HUMAN := preload("res://view/characters/supplied/human.scn")
const TROLL := preload("res://view/characters/supplied/troll.scn")
const RUN_THRESHOLD := 6.4
const SPRINT_THRESHOLD := 6.1
const STRIKE_CONTACT := 0.94

var troll: bool
var player: AnimationPlayer
var skeleton: Skeleton3D
var last_time := -1.0
var last_roar := 0
var gait := &""


func configure(hunter: bool) -> void:
	troll = hunter
	var actor: Node3D = (TROLL if troll else HUMAN).instantiate()
	add_child(actor)
	skeleton = actor.get_node("Skeleton3D")
	player = actor.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(&"idle")
	player.advance(0.0)


func socket(bone: String, offset: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var attachment := BoneAttachment3D.new()
	skeleton.add_child(attachment)
	attachment.bone_name = "mixamorig_" + bone
	var mount := Node3D.new()
	attachment.add_child(mount)
	mount.position = offset
	mount.rotation.y = yaw
	return mount


func stride(motion: Vector2, work: Vector2, seconds: float, speed: float, strike_phase: float = -1.0,
		impact_phase: float = 0.35, roar_until: int = 0) -> void:
	var elapsed := clampf(seconds - last_time, 0.0, 0.1) if last_time >= 0.0 else 0.0
	last_time = seconds
	var moving := not motion.is_zero_approx()
	var direction := motion if moving else work
	if not direction.is_zero_approx():
		# The supplied skeletons face positive Z.
		var desired := atan2(direction.x, direction.y)
		rotation.y = desired if strike_phase >= 0.0 else lerp_angle(rotation.y, desired, 1.0 - exp(-elapsed * 14.0))
	var new_roar := roar_until > last_roar
	last_roar = maxi(roar_until, last_roar)
	if strike_phase >= 0.0:
		_strike(strike_phase, impact_phase)
		return
	if moving:
		if troll and speed >= (SPRINT_THRESHOLD if gait == &"sprint" else RUN_THRESHOLD):
			_run(&"sprint", elapsed, clampf(speed / 8.0, 0.78, 1.65))
		else:
			_run(&"slow_run" if troll else &"run", elapsed, clampf(speed / 5.0, 0.42, 1.47))
		return
	if not work.is_zero_approx():
		_play(&"strike", elapsed, 1.7)
		# Work repeats the supplied swing without leaving its recovery pose on screen.
		if player.current_animation_position >= 1.72:
			player.seek(0.16, true)
	elif new_roar and troll:
		_play(&"roar", elapsed, 1.38)
	elif gait == &"roar" and player.is_playing():
		player.advance(elapsed)
	else:
		_play(&"idle", elapsed, 1.0)


func _run(clip: StringName, delta: float, rate: float) -> void:
	if gait != clip:
		var already_running := gait in [&"run", &"slow_run", &"sprint"]
		# Enter a planted step as soon as the simulation starts moving the body.
		var phase := player.current_animation_position / player.current_animation_length if already_running else 0.18
		player.play(clip, 0.06 if already_running else 0.0)
		player.advance(0.0)
		player.seek(phase * player.current_animation_length, true)
		gait = clip
	player.speed_scale = rate
	player.advance(delta)


func _play(clip: StringName, delta: float, rate: float) -> void:
	if gait != clip or not player.is_playing() or (clip == &"strike" and player.get_playing_speed() == 0.0):
		player.play(clip, 0.13)
		gait = clip
	player.speed_scale = rate
	player.advance(delta)


func _strike(phase: float, impact: float) -> void:
	if gait != &"strike" or player.get_playing_speed() != 0.0:
		player.speed_scale = 1.0
		player.play(&"strike", 0.0, 0.0)
		player.advance(0.0)
		gait = &"strike"
	var sample := remap(phase, 0.0, impact, 0.04, STRIKE_CONTACT) if phase < impact else remap(
		phase, impact, 1.0, STRIKE_CONTACT, player.current_animation_length)
	player.seek(sample, true)


func fall() -> void:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	player.speed_scale = 1.0
	player.play(&"die", 0.10)
	player.animation_finished.connect(_finish_death, CONNECT_ONE_SHOT)


func _finish_death(_clip: StringName) -> void:
	queue_free()
