extends Node3D

var player: CharacterBody3D
var hud: CanvasLayer
var enemies: Array[Node3D] = []
var stats_label: Label
var wave_label: Label
var afterimage_label: Label
var target_panel: PanelContainer
var target_label: Label
var target_health_label: Label
var target_status_label: Label
var target_range_label: Label
var target_health_bar: ProgressBar
var target_health_fill_style: StyleBoxFlat
var parry_label: Label
var resonance_label: Label
var resonance_bar: ProgressBar
var resonance_fill_style: StyleBoxFlat
var health_label: Label
var health_bar: ProgressBar
var health_fill_style: StyleBoxFlat
var afterimage_bar: ProgressBar
var crosshair: Label
var damage_overlay: ColorRect

var wave := 0
var kills := 0
var wave_active := false
var intermission_timer := 0.0

func _ready() -> void:
	randomize()
	_build_arena()
	_spawn_player()
	_build_hud()
	_start_next_wave()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if wave_active and enemies.is_empty():
		wave_active = false
		intermission_timer = 3.0
		if is_instance_valid(player):
			player.call("on_wave_cleared")
	elif not wave_active:
		intermission_timer -= delta
		if intermission_timer <= 0.0:
			_start_next_wave()
	_update_hud(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mat(color: Color, emission: Color = Color.BLACK, roughness: float = 0.82) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
	return material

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
	for i in range(17):
		var t := -16.0 + float(i) * 2.0
		for side in [-1.0, 1.0]:
			_mesh_box(Vector3(side * 17.35, 3.0, t), Vector3(0.22, 5.8, 0.22), _mat(Color(0.24, 0.27, 0.26)))
			_mesh_box(Vector3(t, 3.0, side * 17.35), Vector3(0.22, 5.8, 0.22), _mat(Color(0.24, 0.27, 0.26)))
	for x in [-7.0, 7.0]:
		for z in [-7.0, 7.0]:
			_box(Vector3(x, 2.2, z), Vector3(1.7, 4.4, 1.7), _mat(Color(0.19, 0.21, 0.205)))
			_mesh_box(Vector3(x, 4.45, z), Vector3(2.0, 0.12, 2.0), _mat(Color(0.38, 0.12, 0.075), Color(0.55, 0.045, 0.015)))
			_mesh_box(Vector3(x, 1.0, z), Vector3(1.9, 0.12, 1.9), _mat(Color(0.3, 0.32, 0.29)))
	for z in [-11.0, 11.0]:
		_mesh_box(Vector3(0, 5.7, z), Vector3(25, 0.32, 0.42), _mat(Color(0.17, 0.19, 0.19)))
		for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
			_mesh_box(Vector3(x, 5.45, z), Vector3(0.16, 0.5, 0.16), _mat(Color(0.3, 0.31, 0.28)))
	for i in range(14):
		var angle := randf() * TAU
		var radius := randf_range(12.0, 16.0)
		var point := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var stalk := _mesh_box(point + Vector3(0, randf_range(0.6, 1.4), 0), Vector3(0.16, randf_range(1.0, 2.6), 0.16), _mat(Color(0.25, 0.12, 0.1), Color(0.18, 0.018, 0.008)))
		stalk.rotation.y = angle
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.18, 0.34)
		sphere.height = sphere.radius * 2.0
		node.mesh = sphere
		node.material_override = _mat(Color(0.52, 0.16, 0.09), Color(0.4, 0.025, 0.008))
		node.position = point + Vector3(0, randf_range(1.5, 3.0), 0)
		add_child(node)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58, -32, 0)
	key_light.light_energy = 0.42
	key_light.shadow_enabled = true
	add_child(key_light)
	for point in [Vector3(-12, 4.8, -12), Vector3(12, 4.8, -12), Vector3(-12, 4.8, 12), Vector3(12, 4.8, 12)]:
		var light := OmniLight3D.new()
		light.position = point
		light.light_color = Color(0.82, 0.32, 0.18)
		light.light_energy = 1.25
		light.omni_range = 9.0
		light.shadow_enabled = false
		add_child(light)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.018, 0.022, 0.025)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.22, 0.25, 0.25)
	environment.ambient_light_energy = 0.48
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.12, 0.14, 0.14)
	environment.fog_density = 0.012
	world.environment = environment
	add_child(world)
	_add_retro_post()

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
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player.gd"))
	player.position = Vector3(0, 1.2, 0)
	add_child(player)

func _start_next_wave() -> void:
	wave += 1
	wave_active = true
	var enemy_count := mini(3 + wave, 10)
	for i in range(enemy_count):
		_spawn_enemy(_random_spawn_point())
	
func _random_spawn_point() -> Vector3:
	var candidate := Vector3(0, 0.85, 0)
	for attempt in range(24):
		var angle := randf() * TAU
		var radius := randf_range(11.0, 15.5)
		candidate = Vector3(cos(angle) * radius, 0.85, sin(angle) * radius)
		if not is_instance_valid(player) or candidate.distance_to(player.global_position) > 10.0:
			return candidate
	return candidate

func _spawn_enemy(pos: Vector3) -> void:
	var enemy := CharacterBody3D.new()
	enemy.set_script(load("res://scripts/enemy.gd"))
	enemy.call("configure_for_wave", wave)
	enemy.position = pos
	add_child(enemy)
	enemies.append(enemy)
	enemy.connect("defeated", Callable(self, "_on_enemy_defeated"))
	enemy.tree_exited.connect(_on_enemy_exited.bind(enemy))

func _on_enemy_defeated() -> void:
	kills += 1
	if is_instance_valid(player):
		player.call("on_enemy_killed")

func _on_enemy_exited(enemy: Node3D) -> void:
	enemies.erase(enemy)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 1
	add_child(hud)

	damage_overlay = ColorRect.new()
	damage_overlay.name = "DamageFeedback"
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay.color = Color(0.55, 0.015, 0.008, 0.0)
	damage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(damage_overlay)

	stats_label = Label.new()
	stats_label.position = Vector2(24, 18)
	stats_label.add_theme_font_size_override("font_size", 17)
	stats_label.add_theme_color_override("font_color", Color(0.78, 0.88, 0.83))
	hud.add_child(stats_label)

	wave_label = Label.new()
	wave_label.position = Vector2(24, 47)
	wave_label.add_theme_font_size_override("font_size", 12)
	wave_label.add_theme_color_override("font_color", Color(0.8, 0.32, 0.2))
	hud.add_child(wave_label)

	health_label = Label.new()
	health_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_label.position = Vector2(24, -86)
	health_label.add_theme_font_size_override("font_size", 16)
	health_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	hud.add_child(health_label)

	health_bar = ProgressBar.new()
	health_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_bar.position = Vector2(24, -60)
	health_bar.size = Vector2(220, 12)
	health_bar.min_value = 0
	health_bar.max_value = 100
	health_bar.show_percentage = false
	var health_background := StyleBoxFlat.new()
	health_background.bg_color = Color(0.025, 0.035, 0.035, 0.95)
	health_fill_style = StyleBoxFlat.new()
	health_fill_style.bg_color = Color(0.3, 0.82, 0.42)
	health_bar.add_theme_stylebox_override("background", health_background)
	health_bar.add_theme_stylebox_override("fill", health_fill_style)
	hud.add_child(health_bar)

	afterimage_label = Label.new()
	afterimage_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	afterimage_label.position = Vector2(-270, 22)
	afterimage_label.size = Vector2(245, 24)
	afterimage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	afterimage_label.add_theme_font_size_override("font_size", 14)
	afterimage_label.add_theme_color_override("font_color", Color(0.36, 0.86, 0.82))
	hud.add_child(afterimage_label)

	target_panel = PanelContainer.new()
	target_panel.name = "TargetDiagnostics"
	target_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	target_panel.position = Vector2(-320, 86)
	target_panel.size = Vector2(300, 128)
	target_panel.custom_minimum_size = Vector2(300, 128)
	target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_panel.modulate.a = 0.0
	var target_panel_style := StyleBoxFlat.new()
	target_panel_style.bg_color = Color(0.012, 0.023, 0.026, 0.94)
	target_panel_style.border_color = Color(0.08, 0.55, 0.52, 0.95)
	target_panel_style.set_border_width_all(1)
	target_panel_style.set_corner_radius_all(2)
	target_panel_style.content_margin_left = 11.0
	target_panel_style.content_margin_right = 11.0
	target_panel_style.content_margin_top = 8.0
	target_panel_style.content_margin_bottom = 8.0
	target_panel.add_theme_stylebox_override("panel", target_panel_style)
	hud.add_child(target_panel)

	var target_column := VBoxContainer.new()
	target_column.add_theme_constant_override("separation", 4)
	target_panel.add_child(target_column)

	var target_header := HBoxContainer.new()
	target_column.add_child(target_header)
	var target_header_label := Label.new()
	target_header_label.text = "FIELD SCAN  /  LINK 01"
	target_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_header_label.add_theme_font_size_override("font_size", 10)
	target_header_label.add_theme_color_override("font_color", Color(0.28, 0.82, 0.75))
	target_header.add_child(target_header_label)
	var target_lock_label := Label.new()
	target_lock_label.text = "LOCKED"
	target_lock_label.add_theme_font_size_override("font_size", 10)
	target_lock_label.add_theme_color_override("font_color", Color(0.82, 0.36, 0.2))
	target_header.add_child(target_lock_label)

	target_label = Label.new()
	target_label.text = "SENTINEL  /  TYPE 01"
	target_label.add_theme_font_size_override("font_size", 15)
	target_label.add_theme_color_override("font_color", Color(0.88, 0.91, 0.82))
	target_column.add_child(target_label)

	target_health_label = Label.new()
	target_health_label.text = "CORE INTEGRITY  /  100%"
	target_health_label.add_theme_font_size_override("font_size", 10)
	target_health_label.add_theme_color_override("font_color", Color(0.69, 0.76, 0.72))
	target_column.add_child(target_health_label)

	target_health_bar = ProgressBar.new()
	target_health_bar.custom_minimum_size = Vector2(260, 8)
	target_health_bar.min_value = 0
	target_health_bar.max_value = 100
	target_health_bar.show_percentage = false
	var target_bar_background := StyleBoxFlat.new()
	target_bar_background.bg_color = Color(0.035, 0.055, 0.058)
	target_health_fill_style = StyleBoxFlat.new()
	target_health_fill_style.bg_color = Color(0.86, 0.25, 0.11)
	target_health_bar.add_theme_stylebox_override("background", target_bar_background)
	target_health_bar.add_theme_stylebox_override("fill", target_health_fill_style)
	target_column.add_child(target_health_bar)

	var target_footer := HBoxContainer.new()
	target_column.add_child(target_footer)
	target_status_label = Label.new()
	target_status_label.text = "HOSTILE SIGNATURE  /  TRACKING"
	target_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_status_label.add_theme_font_size_override("font_size", 9)
	target_status_label.add_theme_color_override("font_color", Color(0.58, 0.68, 0.65))
	target_footer.add_child(target_status_label)
	target_range_label = Label.new()
	target_range_label.text = "RANGE  --"
	target_range_label.add_theme_font_size_override("font_size", 9)
	target_range_label.add_theme_color_override("font_color", Color(0.28, 0.82, 0.75))
	target_footer.add_child(target_range_label)

	parry_label = Label.new()
	parry_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	parry_label.position = Vector2(24, -126)
	parry_label.size = Vector2(250, 20)
	parry_label.add_theme_font_size_override("font_size", 12)
	parry_label.add_theme_color_override("font_color", Color(0.3, 0.82, 0.75))
	hud.add_child(parry_label)

	afterimage_bar = ProgressBar.new()
	afterimage_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	afterimage_bar.position = Vector2(-270, 47)
	afterimage_bar.size = Vector2(245, 7)
	afterimage_bar.min_value = 0
	afterimage_bar.max_value = 8.5
	afterimage_bar.show_percentage = false
	var echo_background := StyleBoxFlat.new()
	echo_background.bg_color = Color(0.025, 0.035, 0.035, 0.9)
	var echo_fill := StyleBoxFlat.new()
	echo_fill.bg_color = Color(0.08, 0.78, 0.75)
	afterimage_bar.add_theme_stylebox_override("background", echo_background)
	afterimage_bar.add_theme_stylebox_override("fill", echo_fill)
	hud.add_child(afterimage_bar)

	resonance_label = Label.new()
	resonance_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	resonance_label.position = Vector2(-180, -66)
	resonance_label.size = Vector2(360, 20)
	resonance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resonance_label.add_theme_font_size_override("font_size", 12)
	resonance_label.add_theme_color_override("font_color", Color(0.8, 0.54, 0.34))
	hud.add_child(resonance_label)

	resonance_bar = ProgressBar.new()
	resonance_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	resonance_bar.position = Vector2(-180, -43)
	resonance_bar.size = Vector2(360, 10)
	resonance_bar.min_value = 0
	resonance_bar.max_value = 100
	resonance_bar.show_percentage = false
	var resonance_background := StyleBoxFlat.new()
	resonance_background.bg_color = Color(0.035, 0.045, 0.045, 0.9)
	resonance_fill_style = StyleBoxFlat.new()
	resonance_fill_style.bg_color = Color(0.72, 0.22, 0.1)
	resonance_bar.add_theme_stylebox_override("background", resonance_background)
	resonance_bar.add_theme_stylebox_override("fill", resonance_fill_style)
	hud.add_child(resonance_bar)

	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-7, -17)
	crosshair.add_theme_font_size_override("font_size", 25)
	crosshair.add_theme_color_override("font_color", Color(1.0, 0.42, 0.22))
	hud.add_child(crosshair)

	var help := Label.new()
	help.text = "WASD MOVE   SPACE JUMP   SHIFT DASH   LMB FIRE   RMB / F DEFLECT   E ECHO   ESC MOUSE"
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.position = Vector2(270, -31)
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.48, 0.56, 0.54))
	hud.add_child(help)

func _update_hud(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var health := int(player.get("health"))
	var resonance := float(player.get("resonance"))
	var combo := int(player.get("combo_count"))
	var cooldown := float(player.get("afterimage_cooldown"))
	var overdrive := float(player.get("overdrive_timer"))
	var echo_active := bool(player.call("has_active_echo"))
	var health_ratio := clampf(float(health) / 100.0, 0.0, 1.0)

	stats_label.text = "HOSTILES %02d     ELIMINATIONS %04d" % [enemies.size(), kills]
	wave_label.text = "SECTOR 01   /   INCURSION %02d" % wave if wave_active else "SECTOR CLEAR   /   NEXT INCURSION IN %.1f" % maxf(0.0, intermission_timer)

	health_label.text = "VITAL   %03d / 100" % health
	health_bar.value = health
	health_fill_style.bg_color = Color(0.92, 0.15, 0.08).lerp(Color(0.3, 0.82, 0.42), health_ratio)
	var feedback := float(player.get("damage_feedback_timer"))
	damage_overlay.color = Color(0.55, 0.015, 0.008, feedback * 0.48)

	if overdrive > 0.0:
		resonance_label.text = "RESONANCE OVERDRIVE   /   %.1f SEC" % overdrive
		resonance_fill_style.bg_color = Color(0.08, 0.9, 0.82)
	else:
		resonance_label.text = "RESONANCE   %03d   /   CHAIN x%d" % [int(resonance), combo]
		resonance_fill_style.bg_color = Color(0.72, 0.22, 0.1)
	resonance_bar.value = resonance

	if echo_active:
		afterimage_label.text = "ECHO LIVE   /   SENTINELS DIVERTED"
	else:
		afterimage_label.text = "ECHO   /   READY" if cooldown <= 0.0 else "ECHO   /   RECHARGING"
	afterimage_bar.value = 8.5 - cooldown

	var aiming := bool(player.get("aiming_at_enemy"))
	var target_health := float(player.get("aim_target_health"))
	var target_max_health := float(player.get("aim_target_max_health"))
	var target_distance := float(player.get("aim_target_distance"))
	var target_warning := bool(player.get("aim_target_warning"))
	target_panel.modulate.a = move_toward(target_panel.modulate.a, 1.0 if aiming else 0.0, delta * 8.0)
	target_panel.visible = target_panel.modulate.a > 0.01 or aiming
	if aiming:
		target_health_label.text = "CORE INTEGRITY  /  %03d : %03d" % [roundi(target_health), roundi(target_max_health)]
		target_health_bar.max_value = maxf(target_max_health, 1.0)
		target_health_bar.value = target_health
		target_health_fill_style.bg_color = Color(0.94, 0.72, 0.16) if target_health_ratio(target_health, target_max_health) < 0.3 else Color(0.86, 0.25, 0.11)
		target_status_label.text = "ATTACK TELEGRAPH  /  DEFLECT" if target_warning else "HOSTILE SIGNATURE  /  TRACKING"
		target_status_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.22) if target_warning else Color(0.58, 0.68, 0.65))
		target_range_label.text = "RANGE  %.1f M" % target_distance
	else:
		target_status_label.text = "NO SIGNAL"
	var hit_confirm := float(player.get("hit_confirm_timer"))

	var parry_window := float(player.get("parry_window_timer"))
	var parry_success := float(player.get("parry_success_timer"))
	var parry_cooldown := float(player.get("parry_cooldown_timer"))
	if parry_success > 0.0:
		parry_label.text = "DEFLECT  /  SUCCESS"
		parry_label.add_theme_color_override("font_color", Color(0.18, 1.0, 0.78))
	elif parry_window > 0.0:
		parry_label.text = "DEFLECT  /  WINDOW OPEN"
		parry_label.add_theme_color_override("font_color", Color(1.0, 0.73, 0.24))
	elif parry_cooldown <= 0.0:
		parry_label.text = "RMB / F   DEFLECT READY"
		parry_label.add_theme_color_override("font_color", Color(0.3, 0.82, 0.75))
	else:
		parry_label.text = "DEFLECT RECHARGE  /  %.1f S" % parry_cooldown
		parry_label.add_theme_color_override("font_color", Color(0.48, 0.55, 0.53))
	crosshair.text = "x" if hit_confirm > 0.0 else "+"
	if hit_confirm > 0.0:
		crosshair.add_theme_color_override("font_color", Color(0.92, 1.0, 0.9))
	else:
		crosshair.add_theme_color_override("font_color", Color(0.15, 0.95, 0.84) if aiming else Color(1.0, 0.42, 0.22))

func _add_retro_post() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.name = "RetroPostLayer"
	post_layer.layer = -1
	var overlay := ColorRect.new()
	overlay.name = "RetroGrade"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var post_material := ShaderMaterial.new()
	post_material.shader = load("res://shaders/retro_post.gdshader")
	post_material.set_shader_parameter("pixel_resolution", Vector2(640.0, 360.0))
	post_material.set_shader_parameter("color_steps", 9.0)
	post_material.set_shader_parameter("dither_amount", 0.42)
	post_material.set_shader_parameter("vignette_strength", 0.16)
	post_material.set_shader_parameter("scanline_strength", 0.018)
	overlay.material = post_material
	post_layer.add_child(overlay)
	add_child(post_layer)

func target_health_ratio(current: float, maximum: float) -> float:
	return clampf(current / maxf(maximum, 1.0), 0.0, 1.0)
