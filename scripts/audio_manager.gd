extends Node

const MIX_RATE := 22050
var streams: Dictionary = {}
var ambient_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var sfx_bus_index := -1
var ambience_bus_index := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	sfx_bus_index = _ensure_bus("SFX")
	ambience_bus_index = _ensure_bus("AMBIENCE")
	_set_bus_level(sfx_bus_index, 0.82)
	_set_bus_level(ambience_bus_index, 0.78)

	# Reduced peaks and less noise keep repeated effects from becoming fatiguing.
	streams["carbine"] = _make_clip(0.15, 170.0, 62.0, 0.16, 0.46)
	streams["scatter"] = _make_clip(0.24, 105.0, 38.0, 0.22, 0.5)
	streams["lance"] = _make_clip(0.3, 480.0, 95.0, 0.12, 0.42)
	streams["maul"] = _make_clip(0.28, 78.0, 34.0, 0.18, 0.48)
	streams["impact"] = _make_clip(0.12, 230.0, 58.0, 0.18, 0.38)
	streams["deflect"] = _make_clip(0.19, 840.0, 210.0, 0.1, 0.34)
	streams["hurt"] = _make_clip(0.22, 125.0, 52.0, 0.22, 0.38)
	streams["enemy_attack"] = _make_clip(0.26, 92.0, 180.0, 0.2, 0.38)
	streams["enemy_windup"] = _make_clip(0.22, 130.0, 520.0, 0.12, 0.32)
	streams["enemy_death"] = _make_clip(0.34, 280.0, 48.0, 0.2, 0.4)
	streams["dash"] = _make_clip(0.12, 380.0, 760.0, 0.15, 0.34)
	streams["echo"] = _make_clip(0.38, 620.0, 240.0, 0.1, 0.3)
	_add_sfx_filter()
	_start_ambience()
	_start_background_score()

func _ensure_bus(bus_name: String) -> int:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index >= 0:
		return bus_index
	AudioServer.add_bus()
	bus_index = AudioServer.get_bus_count() - 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, "Master")
	return bus_index

func _add_sfx_filter() -> void:
	if sfx_bus_index < 0:
		return
	var low_pass := AudioEffectLowPassFilter.new()
	low_pass.cutoff_hz = 6800.0
	AudioServer.add_bus_effect(sfx_bus_index, low_pass, 0)

func _set_bus_level(bus_index: int, value: float) -> void:
	if bus_index < 0:
		return
	var level := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_index, level <= 0.001)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(level, 0.001)))

func set_sfx_volume(value: float) -> void:
	_set_bus_level(sfx_bus_index, value)

func set_ambience_volume(value: float) -> void:
	_set_bus_level(ambience_bus_index, value)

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
		var body := sin(phase) * 0.78 + sin(phase * 2.0) * 0.12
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
	var duration := 8.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for i in range(sample_count):
		var time := float(i) / float(MIX_RATE)
		var pulse := 0.82 + 0.08 * sin(TAU * 0.25 * time)
		var low_hum := sin(TAU * 42.0 * time) * 0.12
		var upper_hum := sin(TAU * 63.0 * time) * 0.055
		var overtone := sin(TAU * 84.0 * time) * 0.022
		var value := (low_hum + upper_hum + overtone) * pulse
		samples.encode_s16(i * 2, int(value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func _make_background_score() -> AudioStreamWAV:
	# A slow, beatless minor-tone pad. Its component frequencies complete whole cycles at the loop seam.
	var duration := 8.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for i in range(sample_count):
		var time := float(i) / float(MIX_RATE)
		var swell := 0.84 + 0.16 * sin(TAU * 0.125 * time)
		var root := sin(TAU * 110.0 * time) * 0.42
		var minor_third := sin(TAU * 130.75 * time) * 0.25
		var fifth := sin(TAU * 165.0 * time) * 0.19
		var octave := sin(TAU * 220.0 * time) * 0.09
		var value := (root + minor_third + fifth + octave) * swell * 0.16
		samples.encode_s16(i * 2, int(value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = samples
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func _start_ambience() -> void:
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "ReactorAmbience"
	ambient_player.bus = "AMBIENCE"
	ambient_player.stream = _make_ambience()
	ambient_player.volume_db = -7.0
	add_child(ambient_player)
	ambient_player.play()

func _start_background_score() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.name = "ReactorScore"
	music_player.bus = "AMBIENCE"
	music_player.stream = _make_background_score()
	music_player.volume_db = -5.0
	add_child(music_player)
	music_player.play()

func play_sfx(sound_name: String) -> void:
	if not streams.has(sound_name):
		return
	var player := AudioStreamPlayer.new()
	player.stream = streams[sound_name]
	player.bus = "SFX"
	player.volume_db = -9.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func play_sfx_at(sound_name: String, world_position: Vector3) -> void:
	if not streams.has(sound_name):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = streams[sound_name]
	player.bus = "SFX"
	player.volume_db = -10.0
	player.unit_size = 9.0
	player.max_distance = 32.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()

func set_master_volume(value: float) -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(value, 0.001)))
