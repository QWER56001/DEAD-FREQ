extends Node3D

var player: CharacterBody3D
var hud: CanvasLayer
var enemies: Array[Node3D] = []
var stats_label: Label
var wave_label: Label
var afterimage_label: Label
var relay_label: Label
var target_panel: PanelContainer
var target_label: Label
var target_lock_label: Label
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
var critical_label: Label
var damage_overlay: ColorRect
var reactor_root: Node3D
var reactor_inner_ring: MeshInstance3D
var reactor_core: MeshInstance3D
var reactor_marker: MeshInstance3D
var reactor_fill_light: OmniLight3D
var reactor_clock := 0.0
var surge_ring: MeshInstance3D
var surge_ring_material: StandardMaterial3D
var surge_label: Label
var surge_state := 0
var surge_timer := 21.0
var surge_warning_timer := 0.0
var surge_radius := 0.0
var surge_hit_player := false
var surge_hit_enemies: Dictionary = {}
var weapon_label: Label
var pause_layer: CanvasLayer
var pause_root: Control
var pause_background: ColorRect
var pause_panel: PanelContainer
var pause_column: VBoxContainer
var pause_title_label: Label
var master_volume_slider: HSlider
var sfx_volume_slider: HSlider
var ambience_volume_slider: HSlider
var touch_controls_check: CheckButton
var help_label: Label
var hud_plates: Dictionary = {}
var touch_controls_enabled := false
var is_paused := false

var wave := 0
var kills := 0
var wave_active := false
var intermission_timer := 0.0

const ARENA_HALF_SIZE := 30.0
const UPPER_WALK_CENTER := 22.1
const LOWER_COVER_POSITIONS := [
	Vector2(-18.0, -6.5),
	Vector2(18.0, 6.5),
	Vector2(-6.5, 18.0),
	Vector2(6.5, -18.0)
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_controls_enabled = _load_touch_controls_setting()
	randomize()
	var audio_manager := Node.new()
	audio_manager.name = "AudioManager"
	audio_manager.set_script(load("res://scripts/audio_manager.gd"))
	audio_manager.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(audio_manager)
	_build_arena()
	_spawn_player()
	_build_hud()
	_start_next_wave()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if DisplayServer.is_touchscreen_available() else Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if is_paused:
		return
	if wave_active and enemies.is_empty():
		wave_active = false
		intermission_timer = 3.0
		if is_instance_valid(player):
			player.call("on_wave_cleared")
	elif not wave_active:
		intermission_timer -= delta
		if intermission_timer <= 0.0:
			_start_next_wave()
	_update_reactor(delta)
	_update_hud(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if is_paused:
		return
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

func _build_upper_deck(deck_material: Material, trim_material: Material, dark_material: Material, amber_material: Material, cyan_material: Material) -> void:
	# A continuous upper service ring surrounds a large open atrium above the lower arena.
	var deck_y := 2.75
	var deck_thickness := 0.4
	var north_south_size := Vector3(ARENA_HALF_SIZE * 2.0, deck_thickness, 15.8)
	var east_west_size := Vector3(15.8, deck_thickness, 28.4)
	_box(Vector3(0, deck_y, -UPPER_WALK_CENTER), north_south_size, deck_material)
	_box(Vector3(0, deck_y, UPPER_WALK_CENTER), north_south_size, deck_material)
	_box(Vector3(-UPPER_WALK_CENTER, deck_y, 0), east_west_size, deck_material)
	_box(Vector3(UPPER_WALK_CENTER, deck_y, 0), east_west_size, deck_material)

	var deck_top := deck_y + deck_thickness * 0.5
	for side in [-1.0, 1.0]:
		_mesh_box(Vector3(0, deck_top + 0.025, side * UPPER_WALK_CENTER), Vector3(58.8, 0.05, 0.08), trim_material)
		_mesh_box(Vector3(side * UPPER_WALK_CENTER, deck_top + 0.025, 0), Vector3(0.08, 0.05, 27.8), trim_material)
		_mesh_box(Vector3(side * UPPER_WALK_CENTER, deck_top + 0.03, 0), Vector3(0.16, 0.06, 3.2), cyan_material)
	# Inner atrium guardrails leave wide openings where the two ramps arrive.
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 14.34, deck_top + 0.58, 0), Vector3(0.18, 1.16, 28.4), dark_material)
		_mesh_box(Vector3(side * 14.34, deck_top + 1.18, 0), Vector3(0.25, 0.08, 28.4), trim_material)
		_box(Vector3(side * 11.0, deck_top + 0.58, -14.25), Vector3(14.0, 1.16, 0.18), dark_material)
		_box(Vector3(side * 11.0, deck_top + 0.58, 14.25), Vector3(14.0, 1.16, 0.18), dark_material)
	# Two broad, shallow ramps connect the lower floor to the north and south balconies.
	var ramp_length := 8.7
	var ramp_angle := asin(2.95 / ramp_length)
	var ramp_center_y := 1.34
	for side in [-1.0, 1.0]:
		var ramp_rotation = -ramp_angle * side
		var ramp_z = 10.15 * side
		_ramp_box(Vector3(0, ramp_center_y, ramp_z), Vector3(6.6, 0.28, ramp_length), Vector3(ramp_rotation, 0, 0), deck_material, true)
		for edge in [-1.0, 1.0]:
			_ramp_box(Vector3(edge * 3.28, ramp_center_y + 0.28, ramp_z), Vector3(0.18, 0.72, ramp_length), Vector3(ramp_rotation, 0, 0), dark_material)
			_ramp_box(Vector3(edge * 3.28, ramp_center_y + 0.64, ramp_z), Vector3(0.24, 0.09, ramp_length), Vector3(ramp_rotation, 0, 0), trim_material)
		_mesh_box(Vector3(0, deck_top + 0.045, side * 14.45), Vector3(6.2, 0.07, 0.22), amber_material)
	# Practical lights make the elevated walkways readable from below and above.
	for point in [Vector3(-22.1, 5.25, 0), Vector3(22.1, 5.25, 0), Vector3(0, 5.25, -22.1), Vector3(0, 5.25, 22.1)]:
		var upper_light := OmniLight3D.new()
		upper_light.position = point
		upper_light.light_color = Color(0.58, 0.82, 0.76)
		upper_light.light_energy = 0.95
		upper_light.omni_range = 8.5
		upper_light.shadow_enabled = false
		add_child(upper_light)
	_mesh_box(Vector3(0, 5.78, -22.1), Vector3(24.0, 0.08, 0.1), cyan_material)
	_mesh_box(Vector3(0, 5.78, 22.1), Vector3(24.0, 0.08, 0.1), cyan_material)
	# Upper service cabinets and low cover break up long sight lines without blocking the route.
	for side in [-1.0, 1.0]:
		for z in [-6.4, 6.4]:
			_box(Vector3(side * 18.15, deck_top + 0.82, z), Vector3(1.25, 1.64, 1.6), dark_material)
			_mesh_box(Vector3(side * 18.15, deck_top + 1.66, z), Vector3(1.34, 0.09, 1.68), cyan_material)
	# The upper floor's inner rim is marked so the open atrium reads clearly from either level.
	for side in [-1.0, 1.0]:
		_mesh_box(Vector3(side * 14.34, deck_top + 0.035, 0), Vector3(0.14, 0.07, 26.7), amber_material)
	_mesh_box(Vector3(-11.0, deck_top + 0.035, -14.34), Vector3(6.0, 0.07, 0.14), amber_material)
	_mesh_box(Vector3(11.0, deck_top + 0.035, -14.34), Vector3(6.0, 0.07, 0.14), amber_material)
	_mesh_box(Vector3(-11.0, deck_top + 0.035, 14.34), Vector3(6.0, 0.07, 0.14), amber_material)
	_mesh_box(Vector3(11.0, deck_top + 0.035, 14.34), Vector3(6.0, 0.07, 0.14), amber_material)

func _ramp_box(pos: Vector3, size: Vector3, rotation: Vector3, material: Material, navigation_surface: bool = false) -> void:
	var body := StaticBody3D.new()
	if navigation_surface:
		body.add_to_group("navigation_ramp")
	body.position = pos
	body.rotation = rotation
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

func _build_arena() -> void:
	var concrete := _mat(Color(0.12, 0.135, 0.135), Color.BLACK, 0.96)
	var raised_metal := _mat(Color(0.235, 0.26, 0.255), Color.BLACK, 0.72)
	var edge_metal := _mat(Color(0.4, 0.42, 0.38), Color.BLACK, 0.62)
	var dark_metal := _mat(Color(0.06, 0.07, 0.072), Color.BLACK, 0.5)
	var amber := _mat(Color(0.62, 0.16, 0.055), Color(0.52, 0.055, 0.012), 0.5)
	var cyan := _mat(Color(0.08, 0.34, 0.32), Color(0.035, 0.48, 0.42), 0.5)

	# One architectural footprint: a heavy floor, an upper service ring and four structural corners.
	var arena_size := ARENA_HALF_SIZE * 2.0
	_box(Vector3(0, -0.5, 0), Vector3(arena_size, 1, arena_size), concrete)
	_box(Vector3(0, 6.35, 0), Vector3(arena_size, 0.35, arena_size), dark_metal)

	# Solid collision walls close the arena perimeter and prevent falls into the void.
	_box(Vector3(0, 3.1, -ARENA_HALF_SIZE), Vector3(arena_size, 6.2, 0.65), raised_metal)
	_box(Vector3(0, 3.1, ARENA_HALF_SIZE), Vector3(arena_size, 6.2, 0.65), raised_metal)
	_box(Vector3(-ARENA_HALF_SIZE, 3.1, 0), Vector3(0.65, 6.2, arena_size), raised_metal)
	_box(Vector3(ARENA_HALF_SIZE, 3.1, 0), Vector3(0.65, 6.2, arena_size), raised_metal)
	_mesh_box(Vector3(0, 5.96, -ARENA_HALF_SIZE + 0.38), Vector3(arena_size - 0.6, 0.12, 0.08), edge_metal)
	_mesh_box(Vector3(0, 5.96, ARENA_HALF_SIZE - 0.38), Vector3(arena_size - 0.6, 0.12, 0.08), edge_metal)
	_mesh_box(Vector3(-ARENA_HALF_SIZE + 0.38, 5.96, 0), Vector3(0.08, 0.12, arena_size - 0.6), edge_metal)
	_mesh_box(Vector3(ARENA_HALF_SIZE - 0.38, 5.96, 0), Vector3(0.08, 0.12, arena_size - 0.6), edge_metal)

	_build_upper_deck(raised_metal, edge_metal, dark_metal, amber, cyan)

	# Floor plates and seams are deliberately grouped into broad lanes, not a random grid.
	for i in range(15):
		var lane := -28.0 + float(i) * 4.0
		_mesh_box(Vector3(lane, 0.012, 0), Vector3(0.035, 0.018, 57.0), edge_metal)
		_mesh_box(Vector3(0, 0.013, lane), Vector3(57.0, 0.018, 0.035), edge_metal)
		_mesh_box(Vector3(lane, 0.018, -28.6), Vector3(2.6, 0.025, 0.16), dark_metal)
		_mesh_box(Vector3(lane, 0.018, 28.6), Vector3(2.6, 0.025, 0.16), dark_metal)

	# A double inlaid ring creates a central combat landmark without blocking the route.
	_mesh_torus(Vector3(0, 0.035, 0), 5.25, 5.12, edge_metal, Vector3(PI / 2.0, 0, 0))
	_mesh_torus(Vector3(0, 0.04, 0), 4.82, 4.74, amber, Vector3(PI / 2.0, 0, 0))
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var point := Vector3(cos(angle) * 5.5, 0.035, sin(angle) * 5.5)
		var marker := _mesh_box(point, Vector3(0.75, 0.025, 0.11), amber)
		marker.rotation.y = -angle

	_build_resonance_relays()
	_build_lower_service_cover(raised_metal, edge_metal, dark_metal, amber, cyan)

	# Large corner supports; the pale bands are the arena's readable navigation markers.
	for x in [-26.0, 26.0]:
		for z in [-26.0, 26.0]:
			_box(Vector3(x, 2.6, z), Vector3(2.1, 5.2, 2.1), raised_metal)
			_mesh_box(Vector3(x, 4.65, z), Vector3(2.18, 0.18, 2.18), edge_metal)
			_mesh_box(Vector3(x, 1.05, z), Vector3(2.25, 0.16, 2.25), dark_metal)
			_mesh_box(Vector3(x, 3.2, z - 1.07), Vector3(1.35, 0.09, 0.035), cyan)

	# Four chest-high obstacles make the arena playable, with contrasting upper caps.
	for x in [-12.0, 12.0]:
		for z in [-12.0, 12.0]:
			_box(Vector3(x, 1.8, z), Vector3(1.55, 3.6, 1.55), raised_metal)
			_mesh_box(Vector3(x, 3.66, z), Vector3(1.75, 0.12, 1.75), amber)
			_mesh_box(Vector3(x, 0.12, z), Vector3(1.7, 0.12, 1.7), dark_metal)
			for side in [-1.0, 1.0]:
				_mesh_box(Vector3(x + side * 0.79, 1.8, z), Vector3(0.045, 2.7, 0.8), edge_metal)

	# Wall recesses and light strips make the room feel constructed instead of boxed in.
	for i in range(13):
		var t := -24.0 + float(i) * 4.0
		for side in [-1.0, 1.0]:
			_mesh_box(Vector3(t, 3.5, side * 29.43), Vector3(2.5, 3.2, 0.12), dark_metal)
			_mesh_box(Vector3(t, 5.28, side * 29.34), Vector3(2.2, 0.08, 0.08), amber)
			_mesh_box(Vector3(side * 29.43, 3.5, t), Vector3(0.12, 3.2, 2.5), dark_metal)
			_mesh_box(Vector3(side * 29.34, 5.28, t), Vector3(0.08, 0.08, 2.2), cyan)

	# A suspended reactor gantry ties the four walls together.
	for x in [-24.0, 0.0, 24.0]:
		_mesh_box(Vector3(x, 5.92, 0), Vector3(0.24, 0.32, 54.0), edge_metal)
	for z in [-24.0, 0.0, 24.0]:
		_mesh_box(Vector3(0, 5.92, z), Vector3(54.0, 0.32, 0.24), edge_metal)

	reactor_root = Node3D.new()
	reactor_root.name = "SuspendedReactor"
	reactor_root.position = Vector3(0, 4.9, 0)
	add_child(reactor_root)
	_mesh_torus(Vector3.ZERO, 3.9, 3.72, dark_metal, Vector3(PI / 2.0, 0, 0), reactor_root)
	reactor_inner_ring = _mesh_torus(Vector3(0, -0.2, 0), 2.8, 2.67, amber, Vector3(PI / 2.0, 0, 0), reactor_root)
	_mesh_torus(Vector3(0, -0.42, 0), 1.8, 1.68, edge_metal, Vector3(PI / 2.0, 0, 0), reactor_root)
	reactor_marker = _mesh_box(Vector3(2.82, -0.2, 0), Vector3(0.42, 0.25, 0.34), cyan, reactor_root)
	_mesh_box(Vector3(-2.82, -0.2, 0), Vector3(0.22, 0.18, 0.18), amber, reactor_root)
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var x := cos(angle)
		var z := sin(angle)
		var brace := _mesh_box(Vector3(x * 3.78, -0.1, z * 3.78), Vector3(0.13, 0.55, 0.13), raised_metal, reactor_root)
		brace.rotation.y = -angle
		_mesh_box(Vector3(x * 2.95, -0.2, z * 2.95), Vector3(0.38, 0.12, 0.2), cyan, reactor_root)
	# The hanging core is thin enough to preserve sight lines below the gantry.
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.28
	core_mesh.bottom_radius = 0.48
	core_mesh.height = 1.2
	core_mesh.radial_segments = 6
	reactor_core = MeshInstance3D.new()
	reactor_core.mesh = core_mesh
	reactor_core.position = Vector3(0, -1.02, 0)
	reactor_core.material_override = amber
	reactor_root.add_child(reactor_core)
	_mesh_torus(Vector3(0, -1.02, 0), 0.62, 0.54, cyan, Vector3(PI / 2.0, 0, 0), reactor_root)

	# Organic growth is concentrated at the perimeter and feeds back into the structure.
	for i in range(28):
		var angle := TAU * float(i) / 28.0
		var radius := randf_range(23.0, 28.2)
		var point := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var stalk_height := randf_range(0.8, 2.0)
		var stalk := _mesh_box(point + Vector3(0, stalk_height * 0.5, 0), Vector3(0.13, stalk_height, 0.13), _mat(Color(0.2, 0.09, 0.07), Color(0.16, 0.018, 0.007)), self)
		stalk.rotation.z = cos(angle) * 0.18
		var growth := MeshInstance3D.new()
		var growth_mesh := SphereMesh.new()
		growth_mesh.radius = randf_range(0.16, 0.3)
		growth_mesh.height = growth_mesh.radius * 1.7
		growth_mesh.radial_segments = 6
		growth_mesh.rings = 4
		growth.mesh = growth_mesh
		growth.material_override = amber
		growth.position = point + Vector3(0, stalk_height + 0.1, 0)
		add_child(growth)

	# Directional fill + fixed orange/cyan practicals: avoid a flat single-colour wash.
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-58, -32, 0)
	key_light.light_energy = 0.78
	key_light.light_color = Color(0.78, 0.82, 0.78)
	key_light.shadow_enabled = true
	add_child(key_light)
	# Broad neutral fill lights lift the machinery without bleaching its amber/cyan accents.
	for point in [Vector3(-16.0, 5.45, -16.0), Vector3(16.0, 5.45, -16.0), Vector3(-16.0, 5.45, 16.0), Vector3(16.0, 5.45, 16.0)]:
		var fill := OmniLight3D.new()
		fill.position = point
		fill.light_color = Color(0.78, 0.86, 0.82)
		fill.light_energy = 1.15
		fill.omni_range = 16.0
		fill.shadow_enabled = false
		add_child(fill)
	for point in [Vector3(-21, 4.7, -21), Vector3(21, 4.7, -21), Vector3(-21, 4.7, 21), Vector3(21, 4.7, 21)]:
		var light := OmniLight3D.new()
		light.position = point
		light.light_color = Color(0.95, 0.32, 0.16)
		light.light_energy = 1.05
		light.omni_range = 8.0
		light.shadow_enabled = false
		add_child(light)
	reactor_fill_light = OmniLight3D.new()
	reactor_fill_light.position = Vector3(0, 5.2, 0)
	reactor_fill_light.light_color = Color(0.12, 0.62, 0.58)
	reactor_fill_light.light_energy = 0.86
	reactor_fill_light.omni_range = 14.0
	reactor_fill_light.shadow_enabled = false
	add_child(reactor_fill_light)

	surge_ring_material = _mat(Color(1.0, 0.34, 0.12, 0.72), Color(0.95, 0.12, 0.025), 0.36)
	surge_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surge_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surge_ring = _mesh_torus(Vector3(0, 0.075, 0), 1.0, 0.9, surge_ring_material, Vector3(PI / 2.0, 0, 0))
	surge_ring.visible = false
	surge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025, 0.032, 0.033)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.3, 0.34, 0.33)
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.32
	environment.glow_strength = 0.72
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.14, 0.17, 0.17)
	environment.fog_density = 0.0065
	world.environment = environment
	add_child(world)
	_add_retro_post()

func _update_reactor(delta: float) -> void:
	if not is_instance_valid(reactor_root):
		return
	reactor_clock += delta
	reactor_root.rotation.y += delta * 0.075
	if is_instance_valid(reactor_inner_ring):
		reactor_inner_ring.rotation.y -= delta * 0.16
	if is_instance_valid(reactor_core):
		reactor_core.rotation.y += delta * 0.32
		reactor_core.scale = Vector3.ONE * (1.0 + sin(reactor_clock * 2.1) * 0.025)
	if is_instance_valid(reactor_fill_light):
		reactor_fill_light.light_energy = 0.76 + 0.12 * sin(reactor_clock * 1.8)
	_update_reactor_surge(delta)


func _update_reactor_surge(delta: float) -> void:
	if surge_state == 0:
		surge_timer -= delta
		if surge_timer <= 0.0:
			surge_state = 1
			surge_warning_timer = 2.5
			surge_hit_player = false
			surge_hit_enemies.clear()
	elif surge_state == 1:
		surge_warning_timer = maxf(0.0, surge_warning_timer - delta)
		if is_instance_valid(reactor_fill_light):
			reactor_fill_light.light_color = Color(1.0, 0.28, 0.08)
			reactor_fill_light.light_energy = 1.25 + absf(sin(reactor_clock * 15.0)) * 1.7
		if surge_warning_timer <= 0.0:
			surge_state = 2
			surge_radius = 0.45
			surge_ring.visible = true
			surge_ring.scale = Vector3(0.45, 0.45, 1.0)
	elif surge_state == 2:
		if is_instance_valid(reactor_fill_light):
			reactor_fill_light.light_color = Color(1.0, 0.24, 0.07)
			reactor_fill_light.light_energy = 0.95
		var previous_radius := surge_radius
		surge_radius = minf(surge_radius + delta * 24.0, ARENA_HALF_SIZE - 0.5)
		surge_ring.scale = Vector3(surge_radius, surge_radius, 1.0)
		var ring_fade := clampf((ARENA_HALF_SIZE - surge_radius) / 18.0, 0.0, 1.0)
		surge_ring_material.albedo_color = Color(1.0, 0.34, 0.12, ring_fade * 0.72)
		surge_ring_material.emission = Color(0.95, 0.12, 0.025) * ring_fade
		_apply_reactor_surge_hits(previous_radius, surge_radius)
		if surge_radius >= ARENA_HALF_SIZE - 0.5:
			surge_state = 0
			surge_timer = 26.0
			surge_ring.visible = false
			surge_hit_enemies.clear()
			if is_instance_valid(reactor_fill_light):
				reactor_fill_light.light_color = Color(0.12, 0.62, 0.58)
				reactor_fill_light.light_energy = 0.86


func _apply_reactor_surge_hits(previous_radius: float, current_radius: float) -> void:
	var inner_edge := maxf(0.0, previous_radius - 0.9)
	var outer_edge := current_radius + 0.9
	if is_instance_valid(player) and not surge_hit_player and player.global_position.y < 2.05:
		var player_distance := Vector2(player.global_position.x, player.global_position.z).length()
		if player_distance >= inner_edge and player_distance <= outer_edge:
			surge_hit_player = true
			player.call("damage", 18.0)
			var player_push := Vector3(player.global_position.x, 0.0, player.global_position.z).normalized()
			if player_push.length_squared() < 0.01:
				player_push = Vector3.RIGHT
			player.velocity.x += player_push.x * 7.5
			player.velocity.z += player_push.z * 7.5

	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var enemy := candidate as Node3D
		if not is_instance_valid(enemy) or bool(enemy.get("is_defeated")):
			continue
		if enemy.global_position.y > 2.1:
			continue
		var enemy_id := enemy.get_instance_id()
		if surge_hit_enemies.has(enemy_id):
			continue
		var enemy_distance := Vector2(enemy.global_position.x, enemy.global_position.z).length()
		if enemy_distance < inner_edge or enemy_distance > outer_edge:
			continue
		surge_hit_enemies[enemy_id] = true
		if enemy.has_method("take_damage"):
			enemy.call("take_damage", 26.0)
		if enemy.has_method("receive_melee_hit"):
			var push_direction := Vector3(enemy.global_position.x, 0.0, enemy.global_position.z).normalized()
			enemy.call("receive_melee_hit", push_direction, 8.0)


func _mesh_torus(pos: Vector3, outer_radius: float, inner_radius: float, material: Material, rot: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.outer_radius = outer_radius
	mesh.inner_radius = inner_radius
	mesh.rings = 28
	mesh.ring_segments = 8
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.rotation = rot
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
	return instance

func _mesh_box(pos: Vector3, size: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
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

func _build_resonance_relays() -> void:
	var relay_positions: Array[Vector3] = [
		Vector3(9.2, 0.0, 0.0),
		Vector3(-9.2, 0.0, 0.0),
		Vector3(0.0, 0.0, 9.2),
		Vector3(0.0, 0.0, -9.2)
	]
	var relay_colors: Array[Color] = [
		Color(0.08, 0.82, 0.76),
		Color(0.12, 0.72, 0.92),
		Color(0.92, 0.42, 0.16),
		Color(0.72, 0.58, 0.18)
	]
	for i in range(relay_positions.size()):
		var relay := StaticBody3D.new()
		relay.set_script(load("res://scripts/resonance_relay.gd"))
		relay.call("configure", i, relay_colors[i])
		relay.position = relay_positions[i]
		relay.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(relay)

	# Shallow conduits connect all four relays into a visible closed circuit.
	var conduit_material := _mat(Color(0.08, 0.22, 0.22), Color(0.025, 0.16, 0.15), 0.52)
	var relay_positions: Array[Vector3] = [
		Vector3(9.2, 0.026, 0.0),
		Vector3(0.0, 0.026, 9.2),
		Vector3(-9.2, 0.026, 0.0),
		Vector3(0.0, 0.026, -9.2)
	]
	for i in range(relay_positions.size()):
		var from_point := relay_positions[i]
		var to_point := relay_positions[(i + 1) % relay_positions.size()]
		var delta := to_point - from_point
		var link := _mesh_box((from_point + to_point) * 0.5, Vector3(0.075, 0.028, delta.length()), conduit_material)
		link.rotation.y = atan2(delta.x, delta.z)
	for side in [-1.0, 1.0]:
		_mesh_box(Vector3(side * 7.25, 0.026, 0.0), Vector3(3.0, 0.028, 0.075), conduit_material)
		_mesh_box(Vector3(0.0, 0.026, side * 7.25), Vector3(0.075, 0.028, 3.0), conduit_material)


func _build_lower_service_cover(raised_material: Material, trim_material: Material, dark_material: Material, amber_material: Material, cyan_material: Material) -> void:
	var barricades: Array[Dictionary] = [
		{"position": Vector3(-18.0, 0.88, -6.5), "yaw": 0.18, "accent": amber_material},
		{"position": Vector3(18.0, 0.88, 6.5), "yaw": -0.18, "accent": cyan_material},
		{"position": Vector3(-6.5, 0.88, 18.0), "yaw": PI * 0.5 + 0.18, "accent": cyan_material},
		{"position": Vector3(6.5, 0.88, -18.0), "yaw": PI * 0.5 - 0.18, "accent": amber_material}
	]
	for barricade in barricades:
		var barricade_position: Vector3 = barricade["position"]
		var yaw: float = barricade["yaw"]
		var accent: Material = barricade["accent"]
		_ramp_box(barricade_position, Vector3(3.8, 1.76, 0.82), Vector3(0.0, yaw, 0.0), raised_material)
		var cap := _mesh_box(barricade_position + Vector3.UP * 0.91, Vector3(3.25, 0.07, 0.12), accent)
		cap.rotation.y = yaw
		var base := _mesh_box(barricade_position - Vector3.UP * 0.84, Vector3(3.7, 0.1, 0.9), dark_material)
		base.rotation.y = yaw
		var indicator := _mesh_box(barricade_position + Vector3(0.0, 0.2, 0.43), Vector3(0.38, 0.28, 0.06), trim_material)
		indicator.rotation.y = yaw


func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player.gd"))
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector3(0, 1.2, 0)
	add_child(player)
	player.pause_requested.connect(_toggle_pause)
	player.call("set_touch_controls_enabled", touch_controls_enabled)

func _start_next_wave() -> void:
	wave += 1
	wave_active = true
	var enemy_count := mini(3 + wave, 12)
	for i in range(enemy_count):
		var variant := 0
		if wave >= 3 and i % 5 == 4:
			variant = 2
		elif (wave >= 2 and i % 3 == 2) or (wave == 1 and i == enemy_count - 1):
			variant = 1
		_spawn_enemy(_random_spawn_point(), variant)
	
func _random_spawn_point() -> Vector3:
	var on_upper_level := is_instance_valid(player) and player.global_position.y > 2.7
	var candidate := Vector3.ZERO
	for attempt in range(48):
		if on_upper_level:
			var side := randi_range(0, 3)
			var lane := randf_range(-13.0, 13.0)
			match side:
				0:
					candidate = Vector3(lane, 3.85, -UPPER_WALK_CENTER)
				1:
					candidate = Vector3(lane, 3.85, UPPER_WALK_CENTER)
				2:
					candidate = Vector3(-UPPER_WALK_CENTER, 3.85, lane * 0.78)
				_:
					candidate = Vector3(UPPER_WALK_CENTER, 3.85, lane * 0.78)
			if absf(candidate.x) > 17.0 and absf(absf(candidate.z) - 6.4) < 1.8:
				continue
		else:
			var angle := randf() * TAU
			var radius := randf_range(18.0, 24.0)
			candidate = Vector3(cos(angle) * radius, 0.85, sin(angle) * radius)
			if absf(absf(candidate.x) - 12.0) < 1.25 and absf(absf(candidate.z) - 12.0) < 1.25:
				continue
			var cover_spawn_blocked := false
			for cover_position in LOWER_COVER_POSITIONS:
				if Vector2(candidate.x, candidate.z).distance_to(cover_position) < 2.8:
					cover_spawn_blocked = true
					break
			if cover_spawn_blocked:
				continue
		if not is_instance_valid(player) or candidate.distance_to(player.global_position) > 8.0:
			return candidate
	return candidate

func _spawn_enemy(pos: Vector3, variant: int = 0) -> void:
	var enemy := CharacterBody3D.new()
	enemy.set_script(load("res://scripts/enemy.gd"))
	enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
	enemy.call("configure_for_wave", wave, variant)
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

func _add_hud_plate(plate_name: String, anchor: int, plate_position: Vector2, plate_size: Vector2, accent: Color) -> Panel:
	var plate := Panel.new()
	plate.name = plate_name
	plate.set_anchors_preset(anchor)
	plate.position = plate_position
	plate.size = plate_size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.021, 0.024, 0.88)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.62)
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	style.shadow_size = 4
	plate.add_theme_stylebox_override("panel", style)
	hud.add_child(plate)
	hud_plates[plate_name] = plate
	return plate

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 1
	add_child(hud)

	damage_overlay = ColorRect.new()
	damage_overlay.name = "DamageFeedback"
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay.color = Color(0.55, 0.015, 0.008, 0.0)
	damage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_overlay.z_index = 20
	hud.add_child(damage_overlay)

	# Repeated instrument plates visually unify the HUD without covering the world.
	_add_hud_plate("SectorPlate", Control.PRESET_TOP_LEFT, Vector2(12, 10), Vector2(282, 64), Color(0.68, 0.26, 0.13))
	_add_hud_plate("EchoPlate", Control.PRESET_TOP_RIGHT, Vector2(-282, 10), Vector2(270, 76), Color(0.08, 0.58, 0.54))
	_add_hud_plate("VitalityPlate", Control.PRESET_BOTTOM_LEFT, Vector2(12, -110), Vector2(248, 90), Color(0.3, 0.68, 0.43))
	_add_hud_plate("DeflectPlate", Control.PRESET_BOTTOM_LEFT, Vector2(12, -153), Vector2(248, 32), Color(0.08, 0.58, 0.54))
	_add_hud_plate("ResonancePlate", Control.PRESET_CENTER_BOTTOM, Vector2(-198, -87), Vector2(396, 63), Color(0.68, 0.26, 0.13))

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
	health_background.set_corner_radius_all(2)
	health_fill_style = StyleBoxFlat.new()
	health_fill_style.bg_color = Color(0.3, 0.82, 0.42)
	health_fill_style.set_corner_radius_all(2)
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

	relay_label = Label.new()
	relay_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	relay_label.position = Vector2(-270, 49)
	relay_label.size = Vector2(245, 18)
	relay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	relay_label.add_theme_font_size_override("font_size", 10)
	relay_label.add_theme_color_override("font_color", Color(0.72, 0.58, 0.24))
	hud.add_child(relay_label)

	surge_label = Label.new()
	surge_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	surge_label.position = Vector2(-170, 18)
	surge_label.size = Vector2(340, 24)
	surge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	surge_label.add_theme_font_size_override("font_size", 14)
	surge_label.add_theme_color_override("font_color", Color(1.0, 0.54, 0.2))
	surge_label.visible = false
	hud.add_child(surge_label)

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
	target_lock_label = Label.new()
	target_lock_label.text = "NO LINK"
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
	target_bar_background.set_corner_radius_all(2)
	target_health_fill_style = StyleBoxFlat.new()
	target_health_fill_style.bg_color = Color(0.86, 0.25, 0.11)
	target_health_fill_style.set_corner_radius_all(2)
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
	echo_background.set_corner_radius_all(2)
	var echo_fill := StyleBoxFlat.new()
	echo_fill.bg_color = Color(0.08, 0.78, 0.75)
	echo_fill.set_corner_radius_all(2)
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
	resonance_background.set_corner_radius_all(2)
	resonance_fill_style = StyleBoxFlat.new()
	resonance_fill_style.bg_color = Color(0.72, 0.22, 0.1)
	resonance_fill_style.set_corner_radius_all(2)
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

	critical_label = Label.new()
	critical_label.name = "CriticalHitReadout"
	critical_label.set_anchors_preset(Control.PRESET_CENTER)
	critical_label.position = Vector2(-115, 28)
	critical_label.size = Vector2(230, 26)
	critical_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	critical_label.add_theme_font_size_override("font_size", 14)
	critical_label.add_theme_color_override("font_color", Color(0.18, 1.0, 0.82))
	critical_label.text = "DASH IMPACT  /  CRITICAL"
	critical_label.visible = false
	hud.add_child(critical_label)

	weapon_label = Label.new()
	weapon_label.name = "WeaponReadout"
	weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_label.position = Vector2(-350, -94)
	weapon_label.size = Vector2(330, 24)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.add_theme_font_size_override("font_size", 12)
	weapon_label.add_theme_color_override("font_color", Color(0.82, 0.87, 0.78))
	hud.add_child(weapon_label)

	help_label = Label.new()
	help_label.text = "WASD / TOUCH STICK MOVE   MOUSE / SWIPE LOOK   SPACE / TOUCH JUMP   SHIFT / TOUCH DASH   E ECHO   ESC / II PAUSE"
	help_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help_label.position = Vector2(270, -18)
	help_label.add_theme_font_size_override("font_size", 12)
	help_label.add_theme_color_override("font_color", Color(0.48, 0.56, 0.54))
	hud.add_child(help_label)
	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()
	_build_pause_menu()

func _layout_hud() -> void:
	if not is_instance_valid(hud):
		return
	var mobile := DisplayServer.is_touchscreen_available()
	var vitality_plate := hud_plates.get("VitalityPlate") as Panel
	var deflect_plate := hud_plates.get("DeflectPlate") as Panel
	var resonance_plate := hud_plates.get("ResonancePlate") as Panel
	if mobile:
		# Keep the lower corners clear for the virtual stick and action buttons.
		if is_instance_valid(vitality_plate):
			vitality_plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
			vitality_plate.position = Vector2(12, 82)
			vitality_plate.size = Vector2(224, 48)
		if is_instance_valid(deflect_plate):
			deflect_plate.visible = false
		if is_instance_valid(health_label):
			health_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
			health_label.position = Vector2(24, 86)
			health_label.add_theme_font_size_override("font_size", 13)
		if is_instance_valid(health_bar):
			health_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
			health_bar.position = Vector2(24, 111)
			health_bar.size = Vector2(198, 8)
		if is_instance_valid(parry_label):
			parry_label.visible = false
		if is_instance_valid(target_panel):
			target_panel.position = Vector2(-252, 76)
			target_panel.size = Vector2(232, 128)
			target_panel.custom_minimum_size = Vector2(232, 128)
		if is_instance_valid(target_health_bar):
			target_health_bar.custom_minimum_size = Vector2(208, 8)
		if is_instance_valid(afterimage_label):
			afterimage_label.position = Vector2(-202, 20)
			afterimage_label.size = Vector2(178, 20)
			afterimage_label.add_theme_font_size_override("font_size", 11)
		if is_instance_valid(afterimage_bar):
			afterimage_bar.position = Vector2(-202, 43)
			afterimage_bar.size = Vector2(178, 6)
		if is_instance_valid(weapon_label):
			weapon_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
			weapon_label.position = Vector2(-90, -84)
			weapon_label.size = Vector2(180, 18)
			weapon_label.add_theme_font_size_override("font_size", 9)
			weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if is_instance_valid(resonance_plate):
			resonance_plate.position = Vector2(-112, -58)
			resonance_plate.size = Vector2(224, 44)
		if is_instance_valid(resonance_label):
			resonance_label.position = Vector2(-101, -54)
			resonance_label.size = Vector2(202, 15)
			resonance_label.add_theme_font_size_override("font_size", 9)
		if is_instance_valid(resonance_bar):
			resonance_bar.position = Vector2(-101, -33)
			resonance_bar.size = Vector2(202, 7)
		if is_instance_valid(help_label):
			help_label.visible = false
		if is_instance_valid(stats_label):
			stats_label.add_theme_font_size_override("font_size", 12)
		if is_instance_valid(wave_label):
			wave_label.add_theme_font_size_override("font_size", 10)
	else:
		if is_instance_valid(vitality_plate):
			vitality_plate.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			vitality_plate.position = Vector2(12, -110)
			vitality_plate.size = Vector2(248, 90)
		if is_instance_valid(deflect_plate):
			deflect_plate.visible = true
		if is_instance_valid(health_label):
			health_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			health_label.position = Vector2(24, -86)
			health_label.add_theme_font_size_override("font_size", 16)
		if is_instance_valid(health_bar):
			health_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			health_bar.position = Vector2(24, -60)
			health_bar.size = Vector2(220, 12)
		if is_instance_valid(parry_label):
			parry_label.visible = true
		if is_instance_valid(target_panel):
			target_panel.position = Vector2(-320, 86)
			target_panel.size = Vector2(300, 128)
			target_panel.custom_minimum_size = Vector2(300, 128)
		if is_instance_valid(target_health_bar):
			target_health_bar.custom_minimum_size = Vector2(260, 8)
		if is_instance_valid(afterimage_label):
			afterimage_label.position = Vector2(-270, 22)
			afterimage_label.size = Vector2(245, 24)
			afterimage_label.add_theme_font_size_override("font_size", 14)
		if is_instance_valid(afterimage_bar):
			afterimage_bar.position = Vector2(-270, 47)
			afterimage_bar.size = Vector2(245, 7)
		if is_instance_valid(weapon_label):
			weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			weapon_label.position = Vector2(-350, -94)
			weapon_label.size = Vector2(330, 24)
			weapon_label.add_theme_font_size_override("font_size", 12)
			weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if is_instance_valid(resonance_plate):
			resonance_plate.position = Vector2(-198, -87)
			resonance_plate.size = Vector2(396, 63)
		if is_instance_valid(resonance_label):
			resonance_label.position = Vector2(-180, -66)
			resonance_label.size = Vector2(360, 20)
			resonance_label.add_theme_font_size_override("font_size", 12)
		if is_instance_valid(resonance_bar):
			resonance_bar.position = Vector2(-180, -43)
			resonance_bar.size = Vector2(360, 10)
		if is_instance_valid(help_label):
			help_label.visible = true
		if is_instance_valid(stats_label):
			stats_label.add_theme_font_size_override("font_size", 17)
		if is_instance_valid(wave_label):
			wave_label.add_theme_font_size_override("font_size", 12)


func _build_pause_menu() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.name = "PauseMenu"
	pause_layer.layer = 30
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)

	pause_root = Control.new()
	pause_root.name = "PauseRoot"
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_layer.add_child(pause_root)

	var shade := ColorRect.new()
	shade.name = "PauseShade"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.008, 0.014, 0.016, 0.9)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_root.add_child(shade)

	pause_background = ColorRect.new()
	pause_background.name = "PauseTerminalBackground"
	pause_background.set_anchors_preset(Control.PRESET_CENTER)
	pause_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pause_shader_material := ShaderMaterial.new()
	pause_shader_material.shader = load("res://shaders/pause_terminal.gdshader")
	pause_background.material = pause_shader_material
	pause_root.add_child(pause_background)

	pause_panel = PanelContainer.new()
	pause_panel.name = "PausePanel"
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.custom_minimum_size = Vector2.ZERO
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.006, 0.014, 0.016, 0.22)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	panel_style.shadow_size = 18
	panel_style.shadow_offset = Vector2(0, 8)
	panel_style.border_color = Color(0.16, 0.68, 0.62, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.border_width_left = 4
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left = 20.0
	panel_style.content_margin_right = 20.0
	panel_style.content_margin_top = 18.0
	panel_style.content_margin_bottom = 18.0
	pause_panel.add_theme_stylebox_override("panel", panel_style)
	pause_root.add_child(pause_panel)

	var pause_scroll := ScrollContainer.new()
	pause_scroll.name = "PauseScroll"
	pause_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pause_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pause_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	pause_scroll.follow_focus = true
	pause_panel.add_child(pause_scroll)

	pause_column = VBoxContainer.new()
	pause_column.name = "PauseContent"
	pause_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_column.custom_maximum_size = Vector2(400, 0)
	pause_column.add_theme_constant_override("separation", 9)
	pause_scroll.add_child(pause_column)

	pause_title_label = Label.new()
	pause_title_label.text = "SYSTEM PAUSED"
	pause_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title_label.add_theme_font_size_override("font_size", 24)
	pause_title_label.add_theme_color_override("font_color", Color(0.82, 0.94, 0.87))
	pause_column.add_child(pause_title_label)

	var subtitle := Label.new()
	subtitle.text = "REACTOR BAY  /  SESSION SUSPENDED"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", Color(0.32, 0.72, 0.66))
	pause_column.add_child(subtitle)

	var divider_line := ColorRect.new()
	divider_line.custom_minimum_size = Vector2(0, 1)
	divider_line.color = Color(0.16, 0.42, 0.39, 0.8)
	pause_column.add_child(divider_line)

	var resume_button := Button.new()
	resume_button.text = "RESUME  /  ESC"
	resume_button.custom_minimum_size = Vector2(0, 42)
	resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_button.pressed.connect(_resume_game)
	_style_pause_button(resume_button, true)
	pause_column.add_child(resume_button)

	var restart_button := Button.new()
	restart_button.text = "RESTART RUN"
	restart_button.custom_minimum_size = Vector2(0, 40)
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_button.pressed.connect(_restart_run)
	_style_pause_button(restart_button)
	pause_column.add_child(restart_button)

	touch_controls_check = CheckButton.new()
	touch_controls_check.text = "VIRTUAL TOUCH CONTROLS"
	touch_controls_check.button_pressed = touch_controls_enabled
	touch_controls_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	touch_controls_check.add_theme_font_size_override("font_size", 11)
	touch_controls_check.toggled.connect(_on_touch_controls_toggled)
	pause_column.add_child(touch_controls_check)

	var audio_heading := Label.new()
	audio_heading.text = "AUDIO MIX"
	audio_heading.add_theme_font_size_override("font_size", 10)
	audio_heading.add_theme_color_override("font_color", Color(0.32, 0.72, 0.66))
	pause_column.add_child(audio_heading)

	master_volume_slider = _add_pause_audio_row(pause_column, "MASTER", _current_master_volume(), _on_master_volume_changed)
	sfx_volume_slider = _add_pause_audio_row(pause_column, "SOUND FX", _load_audio_setting("sfx_volume", 0.82), _on_sfx_volume_changed)
	ambience_volume_slider = _add_pause_audio_row(pause_column, "AMBIENCE", _load_audio_setting("ambience_volume", 0.78), _on_ambience_volume_changed)

	var exit_button := Button.new()
	exit_button.text = "EXIT GAME"
	exit_button.custom_minimum_size = Vector2(0, 38)
	exit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_button.pressed.connect(_exit_game)
	_style_pause_button(exit_button)
	pause_column.add_child(exit_button)

	var controls := Label.new()
	controls.name = "PauseControlsHint"
	controls.text = "WASD MOVE  ·  MOUSE LOOK  ·  SPACE JUMP  ·  SHIFT DASH  ·  E ECHO"
	if DisplayServer.is_touchscreen_available():
		controls.text = "STICK MOVE  ·  SWIPE LOOK  ·  JUMP  ·  DASH  ·  ECHO"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.custom_maximum_size = Vector2(400, 0)
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_theme_font_size_override("font_size", 9)
	controls.add_theme_color_override("font_color", Color(0.45, 0.56, 0.53))
	pause_column.add_child(controls)

	pause_layer.visible = false
	_on_master_volume_changed(master_volume_slider.value)
	_on_sfx_volume_changed(sfx_volume_slider.value)
	_on_ambience_volume_changed(ambience_volume_slider.value)
	get_viewport().size_changed.connect(_layout_pause_menu)
	_layout_pause_menu()


func _current_master_volume() -> float:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus < 0:
		return 0.8
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(master_bus)), 0.0, 1.0)


func _add_pause_audio_row(parent: VBoxContainer, title_text: String, initial_value: float, callback: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var title := Label.new()
	title.text = title_text
	title.custom_minimum_size = Vector2(94, 0)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.7, 0.82, 0.77))
	row.add_child(title)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(80, 28)
	slider.value = initial_value
	slider.value_changed.connect(callback)
	row.add_child(slider)
	return slider


func _style_pause_button(button: Button, accent: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.06, 0.14, 0.14, 0.95) if accent else Color(0.045, 0.065, 0.067, 0.96)
	normal.border_color = Color(0.16, 0.68, 0.62, 0.8) if accent else Color(0.2, 0.31, 0.3, 0.75)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.09, 0.23, 0.21, 1.0) if accent else Color(0.075, 0.12, 0.12, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.12, 0.3, 0.27, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color(0.88, 0.96, 0.9))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	button.add_theme_font_size_override("font_size", 12)


func _layout_pause_menu() -> void:
	if not is_instance_valid(pause_panel) or not is_instance_valid(pause_root):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	pause_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_root.offset_left = 0.0
	pause_root.offset_top = 0.0
	pause_root.offset_right = 0.0
	pause_root.offset_bottom = 0.0

	var available_width := maxf(1.0, viewport_size.x - 28.0)
	var available_height := maxf(1.0, viewport_size.y - 28.0)
	var panel_width := minf(440.0, available_width)
	var panel_height := minf(560.0, available_height)
	var left := -panel_width * 0.5
	var top := -panel_height * 0.5

	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = left
	pause_panel.offset_top = top
	pause_panel.offset_right = -left
	pause_panel.offset_bottom = -top
	pause_panel.custom_minimum_size = Vector2.ZERO

	if is_instance_valid(pause_background):
		pause_background.set_anchors_preset(Control.PRESET_CENTER)
		pause_background.offset_left = left
		pause_background.offset_top = top
		pause_background.offset_right = -left
		pause_background.offset_bottom = -top

	if is_instance_valid(pause_title_label):
		var title_size := 24 if panel_width > 360.0 else 20
		pause_title_label.add_theme_font_size_override("font_size", title_size)

func _load_touch_controls_setting() -> bool:
	var settings := ConfigFile.new()
	var result := settings.load("user://settings.cfg")
	if result == OK and settings.has_section_key("controls", "touch_enabled"):
		return bool(settings.get_value("controls", "touch_enabled"))
	return DisplayServer.is_touchscreen_available()

func _save_touch_controls_setting(value: bool) -> void:
	var settings := ConfigFile.new()
	settings.load("user://settings.cfg")
	settings.set_value("controls", "touch_enabled", value)
	settings.save("user://settings.cfg")

func _load_audio_setting(key: String, default_value: float) -> float:
	var settings := ConfigFile.new()
	if settings.load("user://settings.cfg") != OK:
		return default_value
	return clampf(float(settings.get_value("audio", key, default_value)), 0.0, 1.0)

func _save_audio_setting(key: String, value: float) -> void:
	var settings := ConfigFile.new()
	settings.load("user://settings.cfg")
	settings.set_value("audio", key, clampf(value, 0.0, 1.0))
	settings.save("user://settings.cfg")

func _on_sfx_volume_changed(value: float) -> void:
	_save_audio_setting("sfx_volume", value)
	var manager := get_node_or_null("AudioManager")
	if is_instance_valid(manager) and manager.has_method("set_sfx_volume"):
		manager.call("set_sfx_volume", value)

func _on_ambience_volume_changed(value: float) -> void:
	_save_audio_setting("ambience_volume", value)
	var manager := get_node_or_null("AudioManager")
	if is_instance_valid(manager) and manager.has_method("set_ambience_volume"):
		manager.call("set_ambience_volume", value)

func _on_touch_controls_toggled(value: bool) -> void:
	touch_controls_enabled = value
	_save_touch_controls_setting(value)
	if is_instance_valid(player):
		player.call("set_touch_controls_enabled", value)

func _toggle_pause() -> void:
	if is_paused:
		_resume_game()
		return
	is_paused = true
	pause_layer.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume_game() -> void:
	is_paused = false
	get_tree().paused = false
	pause_layer.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if DisplayServer.is_touchscreen_available() else Input.MOUSE_MODE_CAPTURED

func _restart_run() -> void:
	is_paused = false
	get_tree().paused = false
	get_tree().reload_current_scene()

func _exit_game() -> void:
	is_paused = false
	get_tree().paused = false
	get_tree().quit()

func _on_master_volume_changed(value: float) -> void:
	var manager := get_node_or_null("AudioManager")
	if is_instance_valid(manager) and manager.has_method("set_master_volume"):
		manager.call("set_master_volume", value)
	else:
		var master_bus := AudioServer.get_bus_index("Master")
		if master_bus >= 0:
			AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(value, 0.001)))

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

	var current_level := 2 if player.global_position.y > 2.7 else 1
	if DisplayServer.is_touchscreen_available():
		stats_label.text = "HOSTILES %02d   /   KILLS %04d   /   LV %02d" % [enemies.size(), kills, current_level]
		wave_label.text = "INCURSION %02d" % wave if wave_active else "SECTOR CLEAR  /  %.1f S" % maxf(0.0, intermission_timer)
	else:
		stats_label.text = "HOSTILES %02d     ELIMINATIONS %04d     LEVEL %02d" % [enemies.size(), kills, current_level]
		wave_label.text = "SECTOR 01   /   INCURSION %02d" % wave if wave_active else "SECTOR CLEAR   /   NEXT INCURSION IN %.1f" % maxf(0.0, intermission_timer)
	if DisplayServer.is_touchscreen_available():
		weapon_label.text = "%02d  /  %s" % [int(player.get("weapon_index")) + 1, str(player.call("get_weapon_name"))]
	else:
		weapon_label.text = "%02d  /  %s   [1-4 / WHEEL]" % [int(player.get("weapon_index")) + 1, str(player.call("get_weapon_name"))]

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

	if surge_state == 1:
		surge_label.visible = true
		surge_label.text = "REACTOR SURGE  /  DISCHARGE IN %.1f" % surge_warning_timer
		surge_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.18))
	elif surge_state == 2:
		surge_label.visible = true
		surge_label.text = "REACTOR SURGE  /  SHOCKWAVE ACTIVE"
		surge_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.12))
	else:
		surge_label.visible = false

	var relay_ready := 0
	var relay_active := 0
	var relay_recharging := 0
	var relay_linking := 0
	for relay in get_tree().get_nodes_in_group("resonance_relays"):
		if not relay.has_method("get_state_code"):
			continue
		match int(relay.call("get_state_code")):
			0:
				relay_ready += 1
			1:
				relay_recharging += 1
			2:
				relay_active += 1
			3:
				relay_linking += 1
	relay_label.text = "RELAYS  /  %d READY  ·  %d ACTIVE" % [relay_ready, relay_active]
	if relay_linking > 0:
		relay_label.text += "  ·  LINK %d" % relay_linking
		relay_label.add_theme_color_override("font_color", Color(0.2, 0.92, 1.0))
	elif relay_active > 0:
		relay_label.add_theme_color_override("font_color", Color(0.18, 1.0, 0.82))
	elif relay_recharging > 0 and relay_ready == 0:
		relay_label.add_theme_color_override("font_color", Color(0.82, 0.48, 0.2))
	else:
		relay_label.add_theme_color_override("font_color", Color(0.72, 0.58, 0.24))

	var aiming := bool(player.get("aiming_at_enemy"))
	var target_health := float(player.get("aim_target_health"))
	var target_max_health := float(player.get("aim_target_max_health"))
	var target_distance := float(player.get("aim_target_distance"))
	var target_warning := bool(player.get("aim_target_warning"))
	target_panel.modulate.a = move_toward(target_panel.modulate.a, 1.0 if aiming else 0.0, delta * 8.0)
	target_panel.visible = target_panel.modulate.a > 0.01 or aiming
	if aiming:
		target_label.text = "%s  /  HOSTILE" % str(player.get("aim_target_name"))
		target_lock_label.text = "WARNING" if target_warning else "LOCKED"
		target_lock_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.22) if target_warning else Color(0.28, 0.82, 0.75))
		target_health_label.text = "CORE INTEGRITY  /  %03d : %03d" % [roundi(target_health), roundi(target_max_health)]
		target_health_bar.max_value = maxf(target_max_health, 1.0)
		target_health_bar.value = target_health
		target_health_fill_style.bg_color = Color(0.94, 0.72, 0.16) if target_health_ratio(target_health, target_max_health) < 0.3 else Color(0.86, 0.25, 0.11)
		if DisplayServer.is_touchscreen_available():
			target_status_label.text = "WARNING" if target_warning else "TRACKING"
		else:
			target_status_label.text = "ATTACK TELEGRAPH  /  DEFLECT" if target_warning else "HOSTILE SIGNATURE  /  TRACKING"
		target_status_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.22) if target_warning else Color(0.58, 0.68, 0.65))
		target_range_label.text = "RANGE  %.1f M" % target_distance
	else:
		target_lock_label.text = "NO LINK"
		target_status_label.text = "NO SIGNAL"
	var hit_confirm := float(player.get("hit_confirm_timer"))
	var critical_hit := float(player.get("critical_hit_timer"))
	critical_label.visible = critical_hit > 0.0

	var parry_window := float(player.get("parry_window_timer"))
	var parry_success := float(player.get("parry_success_timer"))
	var parry_cooldown := float(player.get("parry_cooldown_timer"))
	if parry_success > 0.0:
		var pulse_hits := int(player.get("parry_pulse_hits"))
		parry_label.text = "DEFLECT  /  PULSE x%d" % pulse_hits if pulse_hits > 0 else "DEFLECT  /  SUCCESS"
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
	if critical_hit > 0.0:
		crosshair.add_theme_color_override("font_color", Color(0.18, 1.0, 0.82))
	elif hit_confirm > 0.0:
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
	post_material.set_shader_parameter("pixel_resolution", Vector2(800.0, 450.0))
	post_material.set_shader_parameter("contrast_strength", 0.82)
	post_material.set_shader_parameter("saturation_strength", 0.88)
	post_material.set_shader_parameter("quantize_strength", 0.28)
	post_material.set_shader_parameter("color_steps", 24.0)
	post_material.set_shader_parameter("dither_amount", 0.035)
	post_material.set_shader_parameter("vignette_strength", 0.065)
	post_material.set_shader_parameter("scanline_strength", 0.006)
	post_material.set_shader_parameter("grain_strength", 0.007)
	overlay.material = post_material
	post_layer.add_child(overlay)
	add_child(post_layer)

func target_health_ratio(current: float, maximum: float) -> float:
	return clampf(current / maxf(maximum, 1.0), 0.0, 1.0)
