extends AudioStreamPlayer

var clips: Dictionary = {}


func play_effect(key: String) -> void:
	if not clips.has(key):
		clips[key] = _synthesize(key)
	stream = clips[key]
	play()


func _synthesize(key: String) -> AudioStreamWAV:
	var preset: Array = {
		"select": [530.0, 760.0, 0.10, 0.0, 0.26],
		"command": [455.0, 340.0, 0.11, 0.12, 0.26],
		"build": [285.0, 500.0, 0.20, 0.12, 0.38],
		"upgrade": [385.0, 684.0, 0.31, 0.0, 0.39],
		"gate": [165.0, 75.0, 0.24, 0.44, 0.42],
		"hit": [174.0, 75.0, 0.15, 0.60, 0.47],
		"tower": [640.0, 240.0, 0.13, 0.28, 0.34],
		"release": [152.0, 247.0, 0.49, 0.08, 0.46],
		"magic": [325.0, 770.0, 0.26, 0.06, 0.42]
	}.get(key, [440.0, 360.0, 0.10, 0.0, 0.30])
	var rate := 16000
	var length := roundi(float(preset[2]) * rate)
	var bytes := PackedByteArray()
	bytes.resize(length * 2)
	var phase := 0.0
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	for index: int in range(length):
		var age := float(index) / length
		phase += TAU * lerpf(float(preset[0]), float(preset[1]), age) / rate
		var noise := random.randf_range(-1.0, 1.0) * float(preset[3])
		var envelope := minf(1.0, age * 50.0) * pow(1.0 - age, 2.0)
		var tone := sin(phase) * 0.76 + sin(phase * 2.0) * 0.13 + noise * (1.0 - age)
		bytes.encode_s16(index * 2, roundi(clampf(tone * envelope, -1.0, 1.0) * 15000 * float(preset[4])))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = rate
	sample.data = bytes
	return sample
