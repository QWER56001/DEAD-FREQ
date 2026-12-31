extends Node3D

var player: CharacterBody3D
var hud: CanvasLayer
var enemies: Array[Node3D] = []
var spawn_timer := 0.0
var stats_label: Label
var wave := 1
var kills := 0
var wave_label: Label

const ARENA_HALF := 18.0

func _ready() -> void:
	randomize()
	_build_arena()
	_spawn_player()
	_spawn_enemies()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	spawn_timer += delta
	if spawn_timer >= 5.5 and enemies.size() < mini(4 + wave, 10):
		spawn_timer = 0.0
		_spawn_enemy(_random_spawn_point())
	if enemies.is_empty():
		wave += 1
		for i in range(mini(3 + wave, 8)):
			_spawn_enemy(_random_spawn_point())
	if player and stats_label:
		stats_label.text = "HP %03d     RESONANCE %03d     HOSTILES %02d     KILLS %04d" % [int(player.health), int(player.resonance), enemies.size(), kills]
		wave_label.text = "SECTOR 01  /  INCURSION %02d" % wave

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mat(color: Color, emission: Color = Color.BLACK, roughness: float = 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	return m

func _build_arena() -> void:
	_box(Vector3(0, -0.55, 0), Vector3(36, 1, 36), _mat(Color(0.105, 0.12, 0.125)))
	for i in range(12):
		var x := -16.0 + float(i) * 32.0 / 11.0
		_mesh_box(Vector3(x, 0.012, 0), Vector3(0.035, 0.018, 34), _mat(Color(0.23, 0.26, 0.25)))
		var z := -16.0 + float(i) * 32.0 / 11.0
		_mesh_box(Vector3(0, 0.014, z), Vector3(34, 0.018, 0.035), _mat(Color(0.23, 0.26, 0.25)))
	for x in [-18.0, 18.0]:
		_box(Vector3(x, 3.2, 0), Vector3(1, 6.4, 36), _mat(Color(0.13, 0.15, 0.15)))
	for z in [-18.0, 18.0]:
		_box(Vector3(0, 3.2, z), Vector3(36, 6.4, 1), _mat(Color(0.13, 0.15, 0.15)))
	# Repeating wall ribs and inset warning panels.
	for i in range(17):
		var t := -16.0 + float(i) * 2.0
		for side in [-1.0, 1.0]:
			_mesh_box(Vector3(side * 17.35, 3.0, t), Vector3(0.22, 5.8, 0.22), _mat(Color(0.24, 0.27, 0.26)))
			_mesh_box(Vector3(t, 3.0, side * 17.35), Vector3(0.22, 5.8, 0.22), _mat(Color(0.24, 0.27, 0.26)))
	# Four chunky pylons create lanes instead of an empty square.
	for x in [-7.0, 7.0]:
		for z in [-7.0, 7.0]:
			_box(Vector3(x, 2.2, z), Vector3(1.7, 4.4, 1.7), _mat(Color(0.19, 0.21, 0.205)))
			_mesh_box(Vector3(x, 4.45, z), Vector3(2.0, 0.12, 2.0), _mat(Color(0.38, 0.12, 0.075), Color(0.55, 0.045, 0.015)))
			_mesh_box(Vector3(x, 1.0, z), Vector3(1.9, 0.12, 1.9), _mat(Color(0.3, 0.32, 0.29)))
	# Suspended industrial crossbeams.
	for z in [-11.0, 11.0]:
		_mesh_box(Vector3(0, 5.7, z), Vector3(25, 0.32, 0.42), _mat(Color(0.17, 0.19, 0.19)))
		for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
			_mesh_box(Vector3(x, 5.45, z), Vector3(0.16, 0.5, 0.16), _mat(Color(0.3, 0.31, 0.28)))
	# Organic growths are fused into the architecture, not floating decorations.
	for i in range(14):
		var angle := randf() * TAU
		var radius := randf_range(12.0, 16.0)
		var p := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var stalk := _mesh_box(p + Vector3(0, randf_range(0.6, 1.4), 0), Vector3(0.16, randf_range(1.0, 2.6), 0.16), _mat(Color(0.25, 0.12, 0.1), Color(0.18, 0.018, 0.008)))
		stalk.rotation.y = angle
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.18, 0.34)
		sphere.height = sphere.radius * 2.0
		node.mesh = sphere
		node.material_override = _mat(Color(0.52, 0.16, 0.09), Color(0.4, 0.025, 0.008))
		node.position = p + Vector3(0, randf_range(1.5, 3.0), 0)
		add_child(node)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58, -32, 0)
	key_light.light_energy = 0.42
	key_light.shadow_enabled = true
	add_child(key_light)
	for p in [Vector3(-12, 4.8, -12), Vector3(12, 4.8, -12), Vector3(-12, 4.8, 12), Vector3(12, 4.8, 12)]:
		var light := OmniLight3D.new()
		light.position = p
		light.light_color = Color(0.82, 0.32, 0.18)
		light.light_energy = 1.25
		light.omni_range = 9.0
		light.shadow_enabled = false
		add_child(light)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.018, 0.022, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.25, 0.25)
	env.ambient_light_energy = 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.14, 0.14)
	env.fog_density = 0.012
	env_node.environment = env
	add_child(env_node)

func _mesh_box(pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	add_child(instance)
	return instance

func _box(pos: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector3(0, 1.2, 0)
	add_child(player)

func _spawn_enemies() -> void:
	for p in [Vector3(10, 0.8, 2), Vector3(-10, 0.8, -3), Vector3(2, 0.8, 13), Vector3(-3, 0.8, -13)]:
		_spawn_enemy(p)

func _random_spawn_point() -> Vector3:
	var p := Vector3.ZERO
	for attempt in range(12):
		p = Vector3(randf_range(-15, 15), 0.9, randf_range(-15, 15))
		if player == null or p.distance_to(player.global_position) > 9.0:
			break
	return p

func _spawn_enemy(pos: Vector3) -> void:
	var enemy := CharacterBody3D.new()
	enemy.set_script(load("res://scripts/enemy.gd"))
	enemy.position = pos
	add_child(enemy)
	enemies.append(enemy)
	enemy.tree_exited.connect(_on_enemy_exited.bind(enemy))

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	stats_label = Label.new()
	stats_label.position = Vector2(24, 20)
	stats_label.add_theme_font_size_override("font_size", 17)
	stats_label.add_theme_color_override("font_color", Color(0.78, 0.88, 0.83))
	stats_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	stats_label.add_theme_constant_override("shadow_offset_x", 2)
	stats_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(stats_label)
	wave_label = Label.new()
	wave_label.position = Vector2(24, 48)
	wave_label.add_theme_font_size_override("font_size", 12)
	wave_label.add_theme_color_override("font_color", Color(0.8, 0.32, 0.2))
	hud.add_child(wave_label)
	var cross := Label.new()
	cross.text = "·"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-5, -17)
	cross.add_theme_font_size_override("font_size", 38)
	cross.add_theme_color_override("font_color", Color(1.0, 0.42, 0.22))
	hud.add_child(cross)
	var help := Label.new()
	help.text = "WASD MOVE   SPACE JUMP   SHIFT DASH   LMB FIRE   E AFTERIMAGE   ESC MOUSE"
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.position = Vector2(24, -34)
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.48, 0.56, 0.54))
	hud.add_child(help)

func _on_enemy_exited(enemy: Node3D) -> void:
	enemies.erase(enemy)
	kills += 1
