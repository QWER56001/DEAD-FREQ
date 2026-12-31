extends Node3D

var player: CharacterBody3D
var hud: CanvasLayer
var enemies: Array[Node3D] = []
var spawn_timer := 0.0
var stats_label: Label

func _ready() -> void:
	_build_arena()
	_spawn_player()
	_spawn_enemies()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	spawn_timer += delta
	if spawn_timer >= 8.0 and enemies.size() < 7:
		spawn_timer = 0.0
		_spawn_enemy(Vector3(randf_range(-11, 11), 0.8, randf_range(-11, 11)))
	if player and stats_label:
		stats_label.text = "DEAD FREQUENCY     RESONANCE %03d     HP %03d     TARGETS %02d     AFTERIMAGE %s" % [int(player.resonance), int(player.health), enemies.size(), "READY" if player.afterimage_cooldown <= 0.0 else "%.1f" % player.afterimage_cooldown]

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_arena() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(30, 1, 30), Color(0.10, 0.12, 0.13))
	for x in [-15.0, 15.0]:
		_box(Vector3(x, 3, 0), Vector3(1, 6, 30), Color(0.16, 0.18, 0.18))
	for z in [-15.0, 15.0]:
		_box(Vector3(0, 3, z), Vector3(30, 6, 1), Color(0.16, 0.18, 0.18))
	for i in range(10):
		var a := float(i) * TAU / 10.0
		var p := Vector3(cos(a) * 9.0, 1.0, sin(a) * 9.0)
		_box(p, Vector3(1.2, 2.5 + randf() * 1.2, 1.2), Color(0.23, 0.25, 0.24))
		var growth := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.28
		mesh.height = 0.56
		growth.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.65, 0.16, 0.10)
		mat.emission_enabled = true
		mat.emission = Color(0.35, 0.035, 0.015)
		growth.material_override = mat
		growth.position = p + Vector3(0, 1.5, 0)
		add_child(growth)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -25, 0)
	light.light_energy = 0.65
	add_child(light)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.27, 0.28)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)

func _box(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mesh_instance.material_override = mat
	body.add_child(mesh_instance)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector3(0, 1.2, 0)
	add_child(player)

func _spawn_enemies() -> void:
	for p in [Vector3(7, 0.8, 2), Vector3(-7, 0.8, -3), Vector3(2, 0.8, 9), Vector3(-4, 0.8, 7)]:
		_spawn_enemy(p)

func _spawn_enemy(pos: Vector3) -> void:
	var enemy := CharacterBody3D.new()
	enemy.set_script(load("res://scripts/enemy.gd"))
	enemy.position = pos
	add_child(enemy)
	enemies.append(enemy)
	enemy.tree_exited.connect(func(): enemies.erase(enemy))

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	stats_label = Label.new()
	stats_label.position = Vector2(22, 18)
	stats_label.add_theme_font_size_override("font_size", 16)
	stats_label.add_theme_color_override("font_color", Color(0.8, 0.92, 0.88))
	hud.add_child(stats_label)
	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-8, -17)
	cross.add_theme_font_size_override("font_size", 28)
	cross.add_theme_color_override("font_color", Color(0.95, 0.35, 0.2))
	hud.add_child(cross)
	var help := Label.new()
	help.text = "WASD MOVE  |  SPACE JUMP  |  SHIFT DASH  |  LMB FIRE  |  E AFTERIMAGE  |  ESC RELEASE MOUSE"
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.position = Vector2(20, -32)
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_color", Color(0.55, 0.62, 0.6))
	hud.add_child(help)
