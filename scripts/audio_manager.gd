extends Node

const MIX_RATE := 22050
var streams: Dictionary = {}
var ambient_player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	streams["carbine"] = _make_clip(0.15, 170.0, 62.0, 0.28, 0.72)
	streams["scatter"] = _make_clip(0.24, 105.0, 38.0, 0.72, 0.9)
	streams["lance"] = _make_clip(0.3, 480.0, 95.0, 0.16, 0.82)
	streams["maul"] = _make_clip(0.28, 78.0, 34.0, 0.58, 0.85)
	streams["impact"] = _make_clip(0.12, 230.0, 58.0, 0.46, 0.75)
	streams["deflect"] = _make_clip(0.19, 840.0, 210.0, 0.12, 0.72)
	streams["hurt"] = _make_clip(0.22, 125.0, 52.0, 0.62, 0.78)
	streams["enemy_attack"] = _make_clip(0.26, 92.0, 180.0, 0.34, 0.68)
	streams["enemy_windup"] = _make_clip(0.22, 130.0, 520.0, 0.16, 0.58)
	streams["enemy_death"] = _make_clip(0.34, 280.0, 48.0, 0.74, 0.72)
	streams["dash"] = _make_clip(0.12, 380.0, 760.0, 0.68, 0.58)
	streams["echo"] = _make_clip(0.38, 620.0, 240.0, 0.18, 0.5)
	_start_ambience()

func _make_clip(duration: float, start_frequency: float, end_frequency: float, grit: float, level: float) -> AudioStreamWAV:
	var sample_count := maxi(1, int(MIX_RATE * duration))
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start_frequency * 137.0 + end_frequency * 53.0 + duration * 10000.0)
	var phase := 0.0
	for i in range(sample_count):
		var time := float(i) / float(sample_count)
		var frequency := lerpf(start_frequency, end_frequency, time)
		phase += TAU * frequency / float(MIX_RATE)
		var envelope := minf(1.0, time * 28.0) * pow(maxf(0.0, 1.0 - time), 1.8)
		var body := sin(phase) * 0.72 + sin(phase * 2.17) * 0.18
		var noise := rng.randf_range(-1.0, 1.0)
		var value := (body * (1.0 - grit) + noise * grit) * envelope * level
		samples.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = samples
	return stream

func _make_ambience() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for i in range(sample_count):
		var time := float(i) / float(sample_count)
		var phase := TAU * time
		var pulse := 0.78 + 0.12 * sin(phase * 0.5)
		var value := (sin(phase * 43.0) * 0.12 + sin(phase * 61.0) * 0.055 + sin(phase * 86.0) * 0.025) * pulse
		samples.encode_s16(i * 2, int(value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = sample_count
	return stream

func _start_ambience() -> void:
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "ReactorAmbience"
	ambient_player.stream = _make_ambience()
	ambient_player.volume_db = -21.0
	add_child(ambient_player)
	ambient_player.play()

func play_sfx(sound_name: String) -> void:
	if not streams.has(sound_name):
		return
	var player := AudioStreamPlayer.new()
	player.stream = streams[sound_name]
	player.volume_db = -7.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func play_sfx_at(sound_name: String, world_position: Vector3) -> void:
	if not streams.has(sound_name):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = streams[sound_name]
	player.volume_db = -5.0
	player.unit_size = 8.0
	player.max_distance = 36.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()

func set_master_volume(value: float) -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(value, 0.001)))
