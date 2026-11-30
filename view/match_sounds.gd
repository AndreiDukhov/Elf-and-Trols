extends Node

const RECORDINGS := {
	"troll_hit": preload("res://audio/troll-hit.mp3"),
	"release": preload("res://audio/hunt-start.mp3"),
	"artifact_drag": preload("res://audio/artifact-drag.mp3"),
	"gate_break": preload("res://audio/gate-break.mp3"),
	"level_up": preload("res://audio/level-up.mp3"),
}
const GAINS := {"troll_hit": 0.22, "release": 0.65}

var players: Dictionary = {}
var volume_linear: float = 1.0:
	set(value):
		volume_linear = value
		for key: String in players:
			players[key].volume_linear = volume_linear * float(GAINS.get(key, 1.0))


func play_effect(key: String) -> void:
	var player: AudioStreamPlayer = players.get(key)
	if player == null:
		player = AudioStreamPlayer.new()
		player.stream = RECORDINGS[key] if RECORDINGS.has(key) else _synthesize(key)
		player.volume_linear = volume_linear * float(GAINS.get(key, 1.0))
		player.max_polyphony = 2 if key in ["troll_hit", "gate_break"] else 1
		add_child(player)
		players[key] = player
	player.play()


func _synthesize(key: String) -> AudioStreamWAV:
	# Short contact sounds: an impact excites decaying material resonances and broadband friction.
	var preset: Array = {
		"select": [0.075, [840, 1770, 3100], 0.021, 0.38, [0.0]],
		"command": [0.095, [490, 1020, 2140], 0.032, 0.41, [0.0]],
		"build": [0.29, [216, 531, 970], 0.048, 0.62, [0.0, 0.115, 0.19]],
		"upgrade": [0.39, [910, 1840, 2820], 0.090, 0.33, [0.0, 0.108]],
		"gate": [0.49, [113, 265, 531], 0.125, 0.82, [0.0, 0.04, 0.21, 0.36]],
		"hit": [0.18, [103, 310, 742], 0.043, 0.75, [0.0, 0.018]],
		"tower": [0.17, [320, 878, 1984], 0.038, 0.77, [0.0, 0.051]],
		"magic": [0.29, [315, 677, 1263], 0.081, 0.49, [0.0, 0.064]]
	}.get(key, [0.1, [440, 700, 1510], 0.028, 0.32, [0.0]])
	var rate := 22050
	var length := roundi(float(preset[0]) * rate)
	var bytes := PackedByteArray()
	bytes.resize(length * 2)
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	var noise_low := 0.0
	var sustain := float(preset[2])
	for index: int in range(length):
		var time := float(index) / rate
		var noise := random.randf_range(-1, 1)
		noise_low = lerpf(noise_low, noise, 0.21)
		var sum := 0.0
		for impact: float in preset[4]:
			var elapsed := time - impact
			if elapsed < 0.0:
				break
			var attack := minf(elapsed * 2600, 1.0)
			var detail := 0.0
			for mode: int in range(preset[1].size()):
				var frequency := float(preset[1][mode])
				var damping := exp(-elapsed * (1.0 + mode * 0.37) / sustain)
				detail += sin(TAU * frequency * elapsed) * damping / (2.5 + mode * 2)
			var friction := (0.67 * noise_low + 0.33 * noise) * exp(-elapsed / (sustain * 0.48))
			sum += attack * (detail + friction * float(preset[3])) / (1.0 + impact * 2.4)
		var tail := clampf(float(length - index) / (rate * 0.031), 0, 1)
		bytes.encode_s16(index * 2, roundi(clampf(sum * tail * 0.72, -0.98, 0.98) * 26000))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = rate
	sample.data = bytes
	return sample
