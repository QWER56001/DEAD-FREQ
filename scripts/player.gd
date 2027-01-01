extends CharacterBody3D

signal pause_requested

const SPEED := 9.0
const JUMP_VELOCITY := 6.4
const MOUSE_SENS := 0.0022
const RECORD_STEP := 0.06
const RECORD_TIME := 2.4
const DASH_MAUL_WINDOW := 0.34
const DASH_PHASE_DURATION := 0.56

var health := 100.0
var resonance := 0.0
var combo_count := 0
var combo_timer := 0.0
var resonance_decay_delay := 0.0
var overdrive_timer := 0.0

var dash_timer := 0.0
var dash_cooldown := 0.0
var dash_combo_window := 0.0
var dash_combo_used := false
var afterimage_cooldown := 0.0
var record_clock := 0.0
var record_elapsed := 0.0
var snapshots: Array[Dictionary] = []

var ghost: Node3D
var ghost_frames: Array[Dictionary] = []
var ghost_clock := 0.0
var ghost_duration := 0.0
var ghost_frame_index := 0
var echo_time_remaining := 0.0

var parry_window_timer := 0.0
var parry_cooldown_timer := 0.0
var parry_success_timer := 0.0
var parry_pulse_hits := 0

var aiming_at_enemy := false
var aim_target_health := 0.0
var aim_target_max_health := 0.0
var aim_target_distance := 0.0
var aim_target_warning := false
var hit_confirm_timer := 0.0
var critical_hit_timer := 0.0
var damage_feedback_timer := 0.0

var camera: Camera3D
var pitch := 0.0
var fire_cooldown := 0.0
var weapon: Node3D
var weapon_home := Vector3(0.32, -0.28, -0.55)
var recoil := 0.0
var move_animation_time := 0.0
var landing_dip := 0.0
var look_sway := Vector2.ZERO
var look_sway_target := Vector2.ZERO
var camera_base_position := Vector3(0, 0.55, 0)
var coil_material: StandardMaterial3D
var parry_ring: MeshInstance3D
var parry_ring_material: StandardMaterial3D
var weapon_models: Array[Node3D] = []
var weapon_names: Array[String] = ["RESONANCE CARBINE", "BREACH SCATTERGUN", "PULSE LANCE", "GRAVITY MAUL"]
var weapon_index := 0
var aim_target_name := "UNKNOWN"
var touch_controls_layer: CanvasLayer
var touch_controls: Node
var virtual_move := Vector2.ZERO
var touch_dash_requested := false
var touch_jump_requested := false

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	collision.shape = capsule
	add_child(collision)

	camera = Camera3D.new()
	camera.position = Vector3(0, 0.55, 0)
	camera.current = true
	camera.fov = 88.0
	add_child(camera)
	_build_weapon()
	_build_parry_visual()
	_build_touch_controls()

func _build_touch_controls() -> void:
	touch_controls_layer = CanvasLayer.new()
	touch_controls_layer.name = "TouchControlsLayer"
	touch_controls_layer.layer = 2
	touch_controls_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(touch_controls_layer)

	touch_controls = Control.new()
	touch_controls.name = "TouchControls"
	touch_controls.set_script(load("res://scripts/touch_controls.gd"))
	touch_controls.process_mode = Node.PROCESS_MODE_PAUSABLE
	touch_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_controls_layer.add_child(touch_controls)
	touch_controls.connect("movement_changed", Callable(self, "_on_touch_movement_changed"))
	touch_controls.connect("look_dragged", Callable(self, "_on_touch_look_dragged"))
	touch_controls.connect("action_changed", Callable(self, "_on_touch_action_changed"))
	touch_controls.connect("pause_pressed", Callable(self, "_on_touch_pause_pressed"))
	touch_controls.call("set_controls_enabled", DisplayServer.is_touchscreen_available())

func set_touch_controls_enabled(value: bool) -> void:
	if is_instance_valid(touch_controls):
		touch_controls.call("set_controls_enabled", value)
	if not value:
		virtual_move = Vector2.ZERO
		touch_dash_requested = false
		touch_jump_requested = false

func _on_touch_movement_changed(value: Vector2) -> void:
	virtual_move = value

func _on_touch_look_dragged(relative: Vector2) -> void:
	rotate_y(-relative.x * 0.0042)
	pitch = clampf(pitch - relative.y * 0.0042, -1.35, 1.35)
	look_sway_target = Vector2(clampf(-relative.x * 0.0009, -0.055, 0.055), clampf(-relative.y * 0.00065, -0.04, 0.04))
	camera.rotation.x = pitch

func _on_touch_action_changed(action: StringName, pressed: bool) -> void:
	match String(action):
		"dash":
			if pressed:
				touch_dash_requested = true
		"jump":
			if pressed:
				touch_jump_requested = true
		"echo":
			if pressed:
				activate_afterimage()

func _on_touch_pause_pressed() -> void:
	pause_requested.emit()

func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.22
	material.roughness = 0.44
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material

func _weapon_part(mesh: Mesh, pos: Vector3, material: Material, parent: Node3D = null, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.rotation = rot
	part.material_override = material
	if parent == null:
		weapon.add_child(part)
	else:
		parent.add_child(part)
	return part

func _weapon_box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _weapon_part(mesh, pos, material, parent, rot)

func _weapon_cylinder(parent: Node3D, height: float, radius: float, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO, sides: int = 8) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	return _weapon_part(mesh, pos, material, parent, rot)

func _weapon_sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, sides: int = 8, rings: int = 4) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = sides
	mesh.rings = rings
	return _weapon_part(mesh, pos, material, parent)

func _weapon_ring(parent: Node3D, inner_radius: float, outer_radius: float, pos: Vector3, material: Material, rot: Vector3 = Vector3(PI / 2.0, 0, 0)) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 20
	mesh.ring_segments = 6
	return _weapon_part(mesh, pos, material, parent, rot)

func _new_weapon_model(model_name: String) -> Node3D:
	var model := Node3D.new()
	model.name = model_name
	weapon.add_child(model)
	weapon_models.append(model)
	return model

func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.name = "WeaponRig"
	weapon.position = weapon_home
	camera.add_child(weapon)
	weapon_models.clear()
	_build_carbine(_new_weapon_model("ResonanceCarbine"))
	_build_scattergun(_new_weapon_model("BreachScattergun"))
	_build_lance(_new_weapon_model("PulseLance"))
	_build_maul(_new_weapon_model("GravityMaul"))
	_select_weapon(0, false)

func _build_carbine(model: Node3D) -> void:
	var dark := _material(Color(0.035, 0.045, 0.05))
	var shell := _material(Color(0.17, 0.21, 0.2))
	var edge := _material(Color(0.4, 0.43, 0.39))
	var rubber := _material(Color(0.018, 0.023, 0.026))
	var red := _material(Color(0.65, 0.16, 0.055), Color(1.0, 0.075, 0.018))
	var pale := _material(Color(0.53, 0.57, 0.5))

	_weapon_box(model, Vector3(0.23, 0.19, 0.53), Vector3(0, 0, 0.015), dark)
	_weapon_box(model, Vector3(0.19, 0.085, 0.39), Vector3(0, 0.115, -0.055), shell)
	_weapon_box(model, Vector3(0.075, 0.035, 0.35), Vector3(0, 0.176, -0.06), edge)
	_weapon_box(model, Vector3(0.15, 0.12, 0.18), Vector3(0, -0.13, 0.19), rubber)
	_weapon_box(model, Vector3(0.19, 0.045, 0.2), Vector3(0, -0.215, 0.13), edge)
	_weapon_cylinder(model, 0.64, 0.055, Vector3(0, 0.005, -0.42), edge, Vector3(PI / 2.0, 0, 0), 8)
	_weapon_box(model, Vector3(0.24, 0.15, 0.14), Vector3(0, 0.005, -0.72), shell)
	_weapon_ring(model, 0.065, 0.092, Vector3(0, 0.005, -0.795), red)
	_weapon_cylinder(model, 0.3, 0.067, Vector3(0.16, -0.02, 0.025), dark, Vector3(0, 0, PI / 2.0), 6)
	_weapon_cylinder(model, 0.26, 0.033, Vector3(0.17, -0.02, 0.025), red, Vector3(0, 0, PI / 2.0), 6)
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.045, 0.075, 0.32), Vector3(side * 0.13, 0.02, -0.23), edge)
		for i in range(3):
			_weapon_box(model, Vector3(0.018, 0.035, 0.052), Vector3(side * 0.156, 0.022, -0.34 + float(i) * 0.085), rubber)
	# Raised sight rail, side service panels and fastener heads add a manufactured profile.
	_weapon_box(model, Vector3(0.10, 0.035, 0.28), Vector3(0, 0.205, -0.16), dark)
	_weapon_box(model, Vector3(0.065, 0.025, 0.14), Vector3(0, 0.232, -0.29), pale)
	_weapon_box(model, Vector3(0.22, 0.045, 0.055), Vector3(0, 0.112, 0.27), dark)
	_weapon_box(model, Vector3(0.12, 0.018, 0.035), Vector3(0, 0.14, 0.30), red)
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.026, 0.105, 0.18), Vector3(side * 0.145, 0.0, 0.055), shell)
		_weapon_sphere(model, 0.018, Vector3(side * 0.164, 0.04, 0.015), edge, 6, 3)
		for i in range(3):
			_weapon_box(model, Vector3(0.018, 0.018, 0.035), Vector3(side * 0.163, -0.005, -0.015 + float(i) * 0.055), rubber)
	_weapon_box(model, Vector3(0.24, 0.035, 0.08), Vector3(0, 0.15, -0.29), pale)
	_weapon_sphere(model, 0.045, Vector3(0, 0.205, -0.29), red, 6, 3)
	coil_material = red

func _build_scattergun(model: Node3D) -> void:
	var dark := _material(Color(0.028, 0.034, 0.036))
	var shell := _material(Color(0.24, 0.25, 0.21))
	var edge := _material(Color(0.46, 0.42, 0.32))
	var rubber := _material(Color(0.035, 0.038, 0.035))
	var brass := _material(Color(0.72, 0.43, 0.12), Color(0.32, 0.12, 0.018))
	var warning := _material(Color(0.72, 0.19, 0.055), Color(0.9, 0.11, 0.02))

	_weapon_box(model, Vector3(0.31, 0.19, 0.47), Vector3(0, 0, 0.035), dark)
	_weapon_box(model, Vector3(0.25, 0.12, 0.25), Vector3(0, 0.12, 0.05), shell)
	_weapon_box(model, Vector3(0.27, 0.14, 0.17), Vector3(0, 0.02, 0.29), edge)
	_weapon_box(model, Vector3(0.2, 0.045, 0.22), Vector3(0, -0.17, 0.13), rubber)
	_weapon_box(model, Vector3(0.18, 0.22, 0.15), Vector3(0, -0.19, 0.22), dark)
	_weapon_box(model, Vector3(0.35, 0.1, 0.34), Vector3(0, -0.095, -0.29), shell)
	for side in [-1.0, 1.0]:
		_weapon_cylinder(model, 0.72, 0.052, Vector3(side * 0.085, 0.035, -0.51), edge, Vector3(PI / 2.0, 0, 0), 8)
		_weapon_cylinder(model, 0.09, 0.071, Vector3(side * 0.085, 0.035, -0.84), dark, Vector3(PI / 2.0, 0, 0), 8)
		_weapon_ring(model, 0.055, 0.074, Vector3(side * 0.085, 0.035, -0.89), warning)
		_weapon_box(model, Vector3(0.035, 0.075, 0.3), Vector3(side * 0.18, 0.035, -0.34), dark)
	# Exposed shells are a visual ammunition readout, not a reload requirement.
	for i in range(3):
		_weapon_cylinder(model, 0.13, 0.034, Vector3(0.19, -0.015, 0.12 - float(i) * 0.115), brass, Vector3(0, 0, PI / 2.0), 8)
		_weapon_cylinder(model, 0.026, 0.036, Vector3(0.255, -0.015, 0.12 - float(i) * 0.115), edge, Vector3(0, 0, PI / 2.0), 8)
	# Reinforced receiver plates, vent cuts and a clear top spine.
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.026, 0.12, 0.24), Vector3(side * 0.18, 0.045, -0.08), edge)
		_weapon_box(model, Vector3(0.035, 0.06, 0.11), Vector3(side * 0.20, 0.055, 0.19), dark)
		for i in range(3):
			_weapon_box(model, Vector3(0.018, 0.022, 0.055), Vector3(side * 0.202, 0.055, -0.14 + float(i) * 0.07), warning)
	_weapon_box(model, Vector3(0.09, 0.045, 0.42), Vector3(0, 0.19, -0.35), dark)
	_weapon_box(model, Vector3(0.06, 0.055, 0.12), Vector3(0, 0.22, -0.72), warning)
	_weapon_box(model, Vector3(0.16, 0.025, 0.15), Vector3(0, 0.18, 0.19), edge)
	_weapon_box(model, Vector3(0.22, 0.028, 0.075), Vector3(0, 0.205, 0.12), warning)
	_weapon_box(model, Vector3(0.08, 0.032, 0.20), Vector3(0, 0.235, -0.22), edge)

func _build_lance(model: Node3D) -> void:
	var dark := _material(Color(0.025, 0.04, 0.045))
	var shell := _material(Color(0.12, 0.2, 0.2))
	var edge := _material(Color(0.42, 0.48, 0.44))
	var rubber := _material(Color(0.02, 0.027, 0.028))
	var cyan := _material(Color(0.08, 0.48, 0.45), Color(0.08, 0.95, 0.83))
	var ceramic := _material(Color(0.58, 0.61, 0.52))

	_weapon_box(model, Vector3(0.2, 0.17, 0.57), Vector3(0, 0, 0.06), dark)
	_weapon_box(model, Vector3(0.16, 0.22, 0.16), Vector3(0, -0.17, 0.22), rubber)
	_weapon_box(model, Vector3(0.27, 0.075, 0.2), Vector3(0, 0.11, 0.1), shell)
	_weapon_cylinder(model, 0.92, 0.044, Vector3(0, 0.015, -0.5), edge, Vector3(PI / 2.0, 0, 0), 7)
	for i in range(4):
		var z := -0.25 - float(i) * 0.16
		_weapon_ring(model, 0.052, 0.073, Vector3(0, 0.015, z), cyan)
	_weapon_cylinder(model, 0.42, 0.025, Vector3(0, 0.015, -0.98), cyan, Vector3(PI / 2.0, 0, 0), 6)
	_weapon_sphere(model, 0.072, Vector3(0, 0.015, -1.12), cyan, 6, 3)
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.045, 0.075, 0.48), Vector3(side * 0.095, 0.015, -0.65), ceramic, Vector3(0, side * 0.1, side * 0.08))
		_weapon_box(model, Vector3(0.035, 0.05, 0.25), Vector3(side * 0.13, 0.015, -0.93), edge, Vector3(0, side * 0.24, 0))
	# An emitter cage and ceramic status plates make the lance read as a precision instrument.
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.055, 0.13, 0.19), Vector3(side * 0.13, 0.035, -0.32), ceramic, Vector3(0, side * 0.12, side * 0.08))
		_weapon_box(model, Vector3(0.025, 0.08, 0.13), Vector3(side * 0.16, 0.035, -0.61), cyan)
		_weapon_sphere(model, 0.025, Vector3(side * 0.17, 0.04, -0.28), cyan, 6, 3)
	_weapon_box(model, Vector3(0.25, 0.045, 0.09), Vector3(0, 0.12, -0.2), ceramic)
	_weapon_box(model, Vector3(0.16, 0.028, 0.10), Vector3(0, -0.06, 0.24), dark)
	_weapon_box(model, Vector3(0.11, 0.015, 0.06), Vector3(0, -0.04, 0.24), cyan)
	_weapon_sphere(model, 0.048, Vector3(0, 0.18, -0.2), cyan, 6, 3)

func _build_maul(model: Node3D) -> void:
	var dark := _material(Color(0.018, 0.026, 0.03))
	var forged := _material(Color(0.27, 0.31, 0.30))
	var edge := _material(Color(0.54, 0.59, 0.52))
	var ceramic := _material(Color(0.16, 0.22, 0.21))
	var grip := _material(Color(0.055, 0.045, 0.04))
	var energy := _material(Color(0.12, 0.62, 0.57), Color(0.08, 1.0, 0.82))
	var amber := _material(Color(0.55, 0.19, 0.065), Color(0.72, 0.12, 0.025))

	# The haft now runs into the head instead of sitting sideways across the view.
	_weapon_cylinder(model, 1.05, 0.052, Vector3(0, -0.015, 0.045), grip, Vector3(PI / 2.0, 0, 0), 8)
	_weapon_cylinder(model, 0.30, 0.083, Vector3(0, -0.015, 0.34), dark, Vector3(PI / 2.0, 0, 0), 8)
	_weapon_cylinder(model, 0.12, 0.09, Vector3(0, -0.015, 0.48), forged, Vector3(PI / 2.0, 0, 0), 8)
	_weapon_sphere(model, 0.075, Vector3(0, -0.015, 0.56), amber, 6, 3)

	# Layered, asymmetric containment head with a bright resonance chamber.
	_weapon_box(model, Vector3(0.62, 0.34, 0.34), Vector3(0, 0.015, -0.48), dark)
	_weapon_box(model, Vector3(0.56, 0.25, 0.29), Vector3(0, 0.02, -0.50), forged)
	_weapon_box(model, Vector3(0.42, 0.17, 0.035), Vector3(0, 0.02, -0.666), ceramic)
	_weapon_box(model, Vector3(0.29, 0.09, 0.026), Vector3(0, 0.02, -0.691), edge)
	_weapon_sphere(model, 0.078, Vector3(0, 0.02, -0.72), energy, 7, 4)
	_weapon_ring(model, 0.085, 0.12, Vector3(0, 0.02, -0.735), energy, Vector3.ZERO)

	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.18, 0.42, 0.34), Vector3(side * 0.31, 0.015, -0.48), forged, Vector3(0, 0, side * -0.12))
		_weapon_box(model, Vector3(0.07, 0.29, 0.36), Vector3(side * 0.405, 0.015, -0.48), edge, Vector3(0, 0, side * -0.12))
		_weapon_cylinder(model, 0.27, 0.105, Vector3(side * 0.31, 0.015, -0.50), energy, Vector3(PI / 2.0, 0, 0), 7)
		_weapon_ring(model, 0.082, 0.105, Vector3(side * 0.31, 0.015, -0.646), amber, Vector3.ZERO)
		_weapon_box(model, Vector3(0.12, 0.07, 0.11), Vector3(side * 0.19, 0.22, -0.43), dark, Vector3(0, 0, side * 0.28))

	# Visible grip collars, etched ribs and a rear counterweight finish the silhouette.
	for i in range(4):
		var z := 0.12 + float(i) * 0.075
		_weapon_box(model, Vector3(0.12, 0.025, 0.035), Vector3(0, -0.015, z), edge)
	for side in [-1.0, 1.0]:
		_weapon_box(model, Vector3(0.035, 0.12, 0.20), Vector3(side * 0.075, 0.015, -0.12), amber)
	_weapon_box(model, Vector3(0.20, 0.12, 0.16), Vector3(0, -0.02, -0.24), dark)
	_weapon_box(model, Vector3(0.18, 0.025, 0.10), Vector3(0, -0.19, -0.48), amber)
	for side in [-1.0, 1.0]:
		_weapon_sphere(model, 0.035, Vector3(side * 0.39, 0.22, -0.48), edge, 6, 3)
	model.rotation.z = -0.055

func _select_weapon(index: int, animate: bool = true) -> void:
	if index < 0 or index >= weapon_models.size():
		return
	weapon_index = index
	for i in range(weapon_models.size()):
		weapon_models[i].visible = i == weapon_index
	fire_cooldown = 0.12
	if animate and is_instance_valid(weapon):
		weapon.position = weapon_home + Vector3(0, -0.16, 0)
		var swap_tween := create_tween()
		swap_tween.tween_property(weapon, "position", weapon_home, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func cycle_weapon(step: int) -> void:
	if weapon_models.is_empty():
		return
	_select_weapon(wrapi(weapon_index + step, 0, weapon_models.size()))

func get_weapon_name() -> String:
	return weapon_names[weapon_index]

func _build_parry_visual() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.66
	ring_mesh.outer_radius = 0.7
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 6
	parry_ring = MeshInstance3D.new()
	parry_ring.name = "DeflectTimingRing"
	parry_ring.mesh = ring_mesh
	parry_ring.position = Vector3(0, 0, -1.6)
	parry_ring.scale = Vector3.ONE * 0.24
	parry_ring_material = StandardMaterial3D.new()
	parry_ring_material.albedo_color = Color(1.0, 0.68, 0.22, 0.0)
	parry_ring_material.emission_enabled = true
	parry_ring_material.emission = Color(1.0, 0.34, 0.06)
	parry_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	parry_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	parry_ring.material_override = parry_ring_material
	parry_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(parry_ring)

func _update_parry_visual(delta: float) -> void:
	if not is_instance_valid(parry_ring) or not is_instance_valid(parry_ring_material):
		return
	var target_alpha := 0.0
	var target_scale := 0.24
	var tint := Color(1.0, 0.68, 0.22)
	if parry_window_timer > 0.0:
		var remaining := clampf(parry_window_timer / 0.23, 0.0, 1.0)
		target_alpha = 0.62 * remaining
		target_scale = 0.82 + (1.0 - remaining) * 0.22
	elif parry_success_timer > 0.0:
		var success := clampf(parry_success_timer / 0.42, 0.0, 1.0)
		target_alpha = 0.82 * success
		target_scale = 1.02 + (1.0 - success) * 0.55
		tint = Color(0.1, 1.0, 0.82)
	parry_ring.scale = parry_ring.scale.lerp(Vector3.ONE * target_scale, delta * 16.0)
	var current := parry_ring_material.albedo_color
	parry_ring_material.albedo_color = Color(tint.r, tint.g, tint.b, move_toward(current.a, target_alpha, delta * 6.5))
	parry_ring_material.emission = tint * (0.8 if target_alpha > 0.0 else 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.35, 1.35)
		look_sway_target = Vector2(clampf(-event.relative.x * 0.0008, -0.055, 0.055), clampf(-event.relative.y * 0.00055, -0.04, 0.04))
		camera.rotation.x = pitch
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				_select_weapon(0)
			KEY_2:
				_select_weapon(1)
			KEY_3:
				_select_weapon(2)
			KEY_4:
				_select_weapon(3)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			shoot()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			begin_parry()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_weapon(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_weapon(-1)
	if event.is_action_pressed("afterimage"):
		activate_afterimage()
	if event.is_action_pressed("parry"):
		begin_parry()

func _physics_process(delta: float) -> void:
	record_elapsed += delta
	var was_on_floor := is_on_floor()

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif Input.is_action_just_pressed("jump") or touch_jump_requested:
		velocity.y = JUMP_VELOCITY
		touch_jump_requested = false

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	input_dir = (input_dir + virtual_move).limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var dash_requested := Input.is_action_just_pressed("dash") or touch_dash_requested
	touch_dash_requested = false
	if dash_requested and dash_cooldown <= 0.0 and direction.length() > 0.1:
		dash_timer = 0.22
		dash_combo_window = DASH_MAUL_WINDOW
		dash_combo_used = false
		dash_cooldown = 0.95
		velocity.x = direction.x * 23.0
		velocity.z = direction.z * 23.0
		_add_resonance(5.0)
		_play_sfx("dash")

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
	else:
		velocity.x = move_toward(velocity.x, direction.x * SPEED, 38.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * SPEED, 38.0 * delta)

	var dash_lane_active := dash_timer > 0.0 or (dash_combo_window > 0.0 and not dash_combo_used)
	if dash_lane_active:
		var dash_heading := Vector3(velocity.x, 0.0, velocity.z).normalized()
		if dash_heading.length_squared() > 0.01:
			_phase_dash_lane_enemies(dash_heading)

	move_and_slide()
	if not was_on_floor and is_on_floor():
		landing_dip = 0.12

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	afterimage_cooldown = maxf(0.0, afterimage_cooldown - delta)
	parry_window_timer = maxf(0.0, parry_window_timer - delta)
	parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)
	parry_success_timer = maxf(0.0, parry_success_timer - delta)
	hit_confirm_timer = maxf(0.0, hit_confirm_timer - delta)
	critical_hit_timer = maxf(0.0, critical_hit_timer - delta)
	dash_combo_window = maxf(0.0, dash_combo_window - delta)
	_update_parry_visual(delta)
	damage_feedback_timer = maxf(0.0, damage_feedback_timer - delta)
	_update_resonance(delta)
	_update_aim_target()

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.65:
		move_animation_time += delta * clampf(horizontal_speed / SPEED, 0.3, 1.35) * 8.5
	var move_factor := clampf(horizontal_speed / SPEED, 0.0, 1.0) if is_on_floor() else 0.0
	var stride := sin(move_animation_time)
	var idle_breath := sin(record_elapsed * 1.35)
	look_sway = look_sway.lerp(look_sway_target, delta * 14.0)
	look_sway_target = look_sway_target.lerp(Vector2.ZERO, delta * 8.0)

	landing_dip = move_toward(landing_dip, 0.0, delta * 0.72)
	var camera_bob_x := sin(move_animation_time * 0.5) * 0.03 * move_factor
	var camera_bob_y := absf(stride) * 0.047 * move_factor
	var dash_dip := clampf(dash_timer / 0.2, 0.0, 1.0) * 0.035
	var camera_target := camera_base_position + Vector3(camera_bob_x, camera_bob_y - landing_dip * 0.46 - dash_dip, 0.0)
	camera.position = camera.position.lerp(camera_target, delta * 14.0)

	var camera_roll_target := -input_dir.x * 0.038 + sin(move_animation_time * 0.5) * 0.014 * move_factor
	var camera_pitch_bob := -absf(stride) * 0.014 * move_factor + idle_breath * 0.0025 + landing_dip * 0.38
	camera.rotation.x = pitch + camera_pitch_bob + look_sway.y
	camera.rotation.y = lerpf(camera.rotation.y, look_sway.x * 0.22, delta * 10.0)
	camera.rotation.z = lerpf(camera.rotation.z, camera_roll_target, delta * 10.0)

	recoil = move_toward(recoil, 0.0, delta * 4.5)
	if is_instance_valid(weapon):
		var weapon_weight := 1.18 if weapon_index == 3 else 1.0
		var sway := Vector3(
			(sin(move_animation_time * 0.5) * 0.024 - input_dir.x * 0.02 + look_sway.x * 0.72) * move_factor + look_sway.x * 0.25,
			(-absf(stride) * 0.035 + idle_breath * 0.004 + look_sway.y * 0.35) * weapon_weight,
			0.0
		)
		var dash_kick := Vector3(0.0, -dash_dip * 0.7, 0.075 * clampf(dash_timer / 0.2, 0.0, 1.0))
		var weapon_target := weapon_home + sway + dash_kick + Vector3(0, recoil * 0.045, recoil * 0.12)
		weapon.position = weapon.position.lerp(weapon_target, delta * 16.0)

		if is_instance_valid(coil_material) and overdrive_timer <= 0.0:
			var idle_pulse := 0.82 + 0.18 * sin(record_elapsed * 4.5)
			coil_material.emission = Color(0.95, 0.07, 0.018) * idle_pulse
		var parry_tilt := 0.0
		if parry_window_timer > 0.0:
			parry_tilt = 0.12
		elif parry_success_timer > 0.0:
			parry_tilt = -0.18
		var weapon_roll := parry_tilt - input_dir.x * 0.075 + sin(move_animation_time * 0.5) * 0.026 * move_factor
		weapon.rotation.z = lerpf(weapon.rotation.z, weapon_roll, delta * 12.0)
		weapon.rotation.y = lerpf(weapon.rotation.y, -input_dir.x * 0.055 - look_sway.x * 0.72 + idle_breath * 0.008, delta * 10.0)
		weapon.rotation.x = lerpf(weapon.rotation.x, recoil * 0.16 + dash_dip * 0.55, delta * 16.0)
		var target_fov := 95.0 if dash_timer > 0.0 else (91.0 if overdrive_timer > 0.0 else (89.5 if move_factor > 0.85 else 88.0))
		if parry_success_timer > 0.0:
			target_fov += 2.0
		camera.fov = lerpf(camera.fov, target_fov, delta * 8.0)

	_record(delta)
	_update_ghost(delta)

func _update_resonance(delta: float) -> void:
	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - delta)
		if overdrive_timer <= 0.0:
			_finish_overdrive()
		return

	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer <= 0.0:
			combo_count = 0

	if resonance_decay_delay > 0.0:
		resonance_decay_delay = maxf(0.0, resonance_decay_delay - delta)
	elif resonance > 0.0:
		resonance = maxf(0.0, resonance - 9.0 * delta)

func _record(delta: float) -> void:
	record_clock += delta
	if record_clock < RECORD_STEP:
		return
	record_clock = fmod(record_clock, RECORD_STEP)
	snapshots.append({
		"time": record_elapsed,
		"position": global_position,
		"yaw": rotation.y
	})
	while not snapshots.is_empty() and float(snapshots[0]["time"]) < record_elapsed - RECORD_TIME:
		snapshots.pop_front()

func _spawn_beam(from: Vector3, to: Vector3, color: Color, width: float, duration: float) -> void:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, maxf(0.05, from.distance_to(to)))
	beam.mesh = mesh
	var material := _material(color, color)
	beam.material_override = material
	get_tree().current_scene.add_child(beam)
	beam.global_position = (from + to) * 0.5
	beam.look_at(to, Vector3.UP)
	var tween := create_tween()
	tween.tween_property(beam, "transparency", 1.0, duration)
	tween.tween_callback(beam.queue_free)

func shoot() -> void:
	match weapon_index:
		0:
			_shoot_carbine()
		1:
			_shoot_scattergun()
		2:
			_shoot_lance()
		3:
			_shoot_maul()

func _shoot_carbine() -> void:
	if fire_cooldown > 0.0:
		return
	var is_overdrive := overdrive_timer > 0.0
	fire_cooldown = 0.105 if is_overdrive else 0.19
	recoil = 1.0
	var hit := _fire_ray(0.0, 80.0, 43.0 if is_overdrive else 34.0, Color(1.0, 0.32, 0.1), 0.04, 0.13)
	if hit:
		_register_combo()
		_add_resonance(7.0 + minf(float(combo_count), 9.0) * 1.25)
	else:
		_break_combo()
	_muzzle_flash(Color(1.0, 0.24, 0.08), 2.8)
	_play_sfx("carbine")

func _shoot_scattergun() -> void:
	if fire_cooldown > 0.0:
		return
	var is_overdrive := overdrive_timer > 0.0
	fire_cooldown = 0.62 if is_overdrive else 0.78
	recoil = 1.65
	var hits := 0
	var pellet_damage := 10.0 if is_overdrive else 8.5
	for pellet in range(8):
		if _fire_ray(0.145, 30.0, pellet_damage, Color(1.0, 0.62, 0.23), 0.022, 0.095):
			hits += 1
	if hits > 0:
		_register_combo()
		_add_resonance(6.0 + float(mini(hits, 8)) * 1.25)
	else:
		_break_combo()
	_muzzle_flash(Color(1.0, 0.56, 0.2), 3.8)
	_play_sfx("scatter")

func _shoot_lance() -> void:
	if fire_cooldown > 0.0:
		return
	var is_overdrive := overdrive_timer > 0.0
	fire_cooldown = 0.66 if is_overdrive else 0.84
	recoil = 1.25
	var origin := camera.global_position
	var direction := (-camera.global_transform.basis.z).normalized()
	var ray_origin := origin
	var end_point := origin + direction * 72.0
	var exclusions: Array[RID] = [get_rid()]
	var targets_hit := 0
	var relay_activated := false
	for pierce_index in range(3):
		var query := PhysicsRayQueryParameters3D.create(ray_origin, origin + direction * 72.0)
		query.exclude = exclusions
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		end_point = hit["position"]
		var collider: Object = hit.get("collider")
		if collider == null:
			break
		if collider.has_method("activate_from_player"):
			relay_activated = bool(collider.call("activate_from_player", self))
			break
		if not collider.has_method("take_damage"):
			break
		var damage_amount := 58.0 if pierce_index == 0 else (34.0 if pierce_index == 1 else 22.0)
		if is_overdrive:
			damage_amount *= 1.12
		collider.call("take_damage", damage_amount)
		targets_hit += 1
		if collider is CollisionObject3D:
			exclusions.append((collider as CollisionObject3D).get_rid())
		ray_origin = end_point + direction * 0.16
	_spawn_beam(origin, end_point, Color(0.08, 1.0, 0.86) if targets_hit > 0 or relay_activated else Color(0.06, 0.52, 0.5), 0.075, 0.19)
	if targets_hit > 0 or relay_activated:
		_register_combo()
		_add_resonance(9.0 + float(targets_hit) * 4.0)
		hit_confirm_timer = 0.18
	else:
		_break_combo()
	_muzzle_flash(Color(0.08, 0.95, 0.82), 4.2)
	_play_sfx("lance")

func _shoot_maul() -> void:
	if fire_cooldown > 0.0:
		return
	fire_cooldown = 0.9 if overdrive_timer <= 0.0 else 0.72
	var dash_combo_ready := dash_combo_window > 0.0 and not dash_combo_used
	if dash_combo_ready:
		dash_combo_used = true
		recoil = 1.35
	else:
		recoil = 0.8

	var maul_model: Node3D = weapon_models[3]
	if dash_combo_ready:
		maul_model.rotation = Vector3(-1.28, 0.0, 1.05)
		var dash_swing := create_tween()
		dash_swing.tween_property(maul_model, "rotation", Vector3(1.42, 0.0, -1.12), 0.075).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		dash_swing.tween_property(maul_model, "rotation", Vector3.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		maul_model.rotation = Vector3(-0.75, 0.0, 0.72)
		var swing := create_tween()
		swing.tween_property(maul_model, "rotation", Vector3(1.05, 0.0, -0.82), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		swing.tween_property(maul_model, "rotation", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var facing := -camera.global_transform.basis.z
	var flat_direction := Vector3(facing.x, 0.0, facing.z).normalized()
	var struck := 0

	if dash_combo_ready:
		var dash_targets := _find_dash_maul_targets(flat_direction)
		if not dash_targets.is_empty():
			var critical_damage := (94.0 if overdrive_timer > 0.0 else 82.0) * 2.35
			# Carry the player through the whole cluster instead of stopping at its first body.
			dash_timer = maxf(dash_timer, 0.18)
			velocity.x = flat_direction.x * 23.0
			velocity.z = flat_direction.z * 23.0
			for dash_target in dash_targets:
				dash_target.call("begin_dash_pass_through", DASH_PHASE_DURATION)
				dash_target.call("take_damage", critical_damage)
				if dash_target.has_method("receive_melee_hit"):
					dash_target.call("receive_melee_hit", flat_direction, 5.5)
				_spawn_beam(global_position + Vector3.UP * 0.78, dash_target.global_position + Vector3.UP * 0.52, Color(0.14, 1.0, 0.82), 0.13, 0.15)
			struck = dash_targets.size()
			critical_hit_timer = 0.72
			hit_confirm_timer = 0.38
			_add_resonance(18.0 + float(mini(struck - 1, 5)) * 2.5)
			_register_combo()
			_play_sfx("impact")
		else:
			struck = _perform_standard_maul_swing(flat_direction)
	else:
		struck = _perform_standard_maul_swing(flat_direction)

	if struck <= 0:
		_break_combo()
	_play_sfx("maul")
	_muzzle_flash(Color(0.08, 0.95, 0.82), 2.0 if struck > 0 else 1.5)


func _find_dash_maul_targets(flat_direction: Vector3) -> Array[Node3D]:
	var targets: Array[Node3D] = []
	var impact_center := global_position + flat_direction * 2.75
	var ray_exclusions: Array[RID] = [get_rid()]
	for hostile in get_tree().get_nodes_in_group("hostiles"):
		if hostile is CollisionObject3D:
			ray_exclusions.append((hostile as CollisionObject3D).get_rid())

	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var target := candidate as Node3D
		if not is_instance_valid(target) or bool(target.get("is_defeated")):
			continue
		if not target.has_method("take_damage") or not target.has_method("begin_dash_pass_through"):
			continue
		var offset := target.global_position - impact_center
		var horizontal_offset := Vector3(offset.x, 0.0, offset.z)
		if horizontal_offset.length() > 2.85 or absf(offset.y) > 1.95:
			continue
		var from_player := target.global_position - global_position
		var flat_to_target := Vector3(from_player.x, 0.0, from_player.z)
		if flat_to_target.length() > 0.1 and flat_direction.dot(flat_to_target.normalized()) < 0.24:
			continue
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.65, target.global_position + Vector3.UP * 0.55)
		ray.exclude = ray_exclusions
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		targets.append(target)
	return targets


func _phase_dash_lane_enemies(flat_direction: Vector3) -> void:
	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var target := candidate as Node3D
		if not is_instance_valid(target) or bool(target.get("is_defeated")):
			continue
		if not target.has_method("begin_dash_pass_through"):
			continue
		var offset := target.global_position - global_position
		if absf(offset.y) > 1.95:
			continue
		var horizontal := Vector3(offset.x, 0.0, offset.z)
		var along_dash := horizontal.dot(flat_direction)
		if along_dash < -0.7 or along_dash > 7.2:
			continue
		var lateral_distance := (horizontal - flat_direction * along_dash).length()
		if lateral_distance > 3.0:
			continue
		var existing_timer = target.get("dash_pass_timer")
		if existing_timer is Timer and existing_timer.time_left > 0.0:
			continue
		target.call("begin_dash_pass_through", DASH_PHASE_DURATION)


func _perform_standard_maul_swing(flat_direction: Vector3) -> int:
	var origin := camera.global_position
	var center := origin + flat_direction * 1.7 + Vector3(0, -0.42, 0)
	var hit_shape := SphereShape3D.new()
	hit_shape.radius = 2.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hit_shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.exclude = [get_rid()]
	query.collide_with_bodies = true
	var contacts := get_world_3d().direct_space_state.intersect_shape(query, 16)
	var struck := 0

	for contact in contacts:
		var target: Object = contact.get("collider")
		if target == null or not target.has_method("take_damage"):
			continue
		var target_node := target as Node3D
		if not is_instance_valid(target_node):
			continue
		var to_target := target_node.global_position - global_position
		to_target.y = 0.0
		if to_target.length() > 0.001 and flat_direction.dot(to_target.normalized()) < 0.18:
			continue
		var impact := 94.0 if overdrive_timer > 0.0 else 82.0
		target.call("take_damage", impact)
		if target.has_method("receive_melee_hit"):
			target.call("receive_melee_hit", flat_direction, 12.0)
		struck += 1
		hit_confirm_timer = 0.2
		_add_resonance(5.5)

	if struck > 0:
		_register_combo()
		_play_sfx("impact")
	return struck

func _fire_ray(spread: float, max_distance: float, damage_amount: float, color: Color, width: float, duration: float) -> bool:
	var origin := camera.global_position
	var direction := (-camera.global_transform.basis.z).normalized()
	if spread > 0.0:
		direction = (direction
			+ camera.global_transform.basis.x * randf_range(-spread, spread)
			+ camera.global_transform.basis.y * randf_range(-spread, spread)).normalized()
	var destination := origin + direction * max_distance
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end_point: Vector3 = hit["position"] if not hit.is_empty() else destination
	if not hit.is_empty():
		var target: Object = hit.get("collider")
		if target != null and target.has_method("activate_from_player"):
			var activated := bool(target.call("activate_from_player", self))
			_spawn_beam(origin, end_point, Color(0.12, 1.0, 0.84) if activated else color.darkened(0.2), width, duration)
			hit_confirm_timer = 0.14 if activated else 0.0
			return activated
		if target != null and target.has_method("take_damage"):
			target.call("take_damage", damage_amount)
			_spawn_beam(origin, end_point, color, width, duration)
			hit_confirm_timer = 0.14
			return true
	_spawn_beam(origin, end_point, color.darkened(0.32), width * 0.72, duration * 0.78)
	return false

func _break_combo() -> void:
	combo_count = 0
	combo_timer = 0.0

func _muzzle_flash(color: Color, energy: float) -> void:
	var muzzle_flash := OmniLight3D.new()
	muzzle_flash.light_color = color
	muzzle_flash.light_energy = energy
	muzzle_flash.omni_range = 4.5
	muzzle_flash.position = Vector3(0.32, -0.22, -1.0)
	camera.add_child(muzzle_flash)
	var flash_tween := create_tween()
	flash_tween.tween_property(muzzle_flash, "light_energy", 0.0, 0.065)
	flash_tween.tween_callback(muzzle_flash.queue_free)

func _play_sfx(sound_name: String) -> void:
	var manager := get_tree().current_scene.get_node_or_null("AudioManager")
	if is_instance_valid(manager) and manager.has_method("play_sfx"):
		manager.call("play_sfx", sound_name)

func _update_aim_target() -> void:
	aiming_at_enemy = false
	aim_target_health = 0.0
	aim_target_max_health = 0.0
	aim_target_distance = 0.0
	aim_target_warning = false
	if not is_instance_valid(camera):
		return
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 70.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var target: Object = hit["collider"]
	if target == null or not target.has_method("take_damage"):
		return
	aiming_at_enemy = true
	aim_target_health = float(target.get("health"))
	aim_target_max_health = float(target.get("max_health"))
	aim_target_distance = origin.distance_to(hit["position"])
	aim_target_warning = bool(target.get("attack_warning"))
	aim_target_name = str(target.get("type_name"))

func has_active_echo() -> bool:
	return is_instance_valid(ghost)

func begin_parry() -> void:
	if parry_cooldown_timer > 0.0 or parry_window_timer > 0.0:
		return
	parry_window_timer = 0.23
	parry_cooldown_timer = 1.35
	parry_pulse_hits = 0
	_play_sfx("deflect")

func resolve_parry(attacker: Node3D) -> bool:
	if parry_window_timer <= 0.0:
		return false
	parry_window_timer = 0.0
	parry_success_timer = 0.42
	if is_instance_valid(attacker) and attacker.has_method("on_parried"):
		attacker.call("on_parried")
	parry_pulse_hits = _emit_deflect_pulse()
	_add_resonance(12.0 + minf(float(parry_pulse_hits), 5.0) * 2.0)
	if parry_pulse_hits > 0:
		_play_sfx("impact")
	return true


func _emit_deflect_pulse() -> int:
	var struck := 0
	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var target := candidate as Node3D
		if not is_instance_valid(target) or bool(target.get("is_defeated")):
			continue
		if not target.has_method("take_damage"):
			continue
		var offset := target.global_position - global_position
		if absf(offset.y) > 1.9 or offset.length() > 4.35:
			continue
		var push_direction := Vector3(offset.x, 0.0, offset.z).normalized()
		if push_direction.length_squared() < 0.01:
			push_direction = -global_transform.basis.z
		target.call("take_damage", 14.0)
		if target.has_method("receive_melee_hit"):
			target.call("receive_melee_hit", push_direction, 5.6)
		struck += 1
	return struck

func _register_combo() -> void:
	combo_count += 1
	combo_timer = 2.35

func _add_resonance(amount: float) -> void:
	if overdrive_timer > 0.0:
		return
	resonance = clampf(resonance + amount, 0.0, 100.0)
	resonance_decay_delay = 2.4
	if resonance >= 100.0:
		_start_overdrive()

func _start_overdrive() -> void:
	if overdrive_timer > 0.0:
		return
	resonance = 100.0
	overdrive_timer = 5.0
	if is_instance_valid(coil_material):
		coil_material.emission = Color(0.08, 1.0, 0.88)
		coil_material.albedo_color = Color(0.18, 0.8, 0.72)

func _finish_overdrive() -> void:
	overdrive_timer = 0.0
	resonance = 34.0
	resonance_decay_delay = 1.3
	combo_count = 0
	if is_instance_valid(coil_material):
		coil_material.emission = Color(0.9, 0.055, 0.012)
		coil_material.albedo_color = Color(0.7, 0.17, 0.07)

func on_relay_pulse(hit_count: int) -> void:
	if hit_count <= 0:
		return
	_add_resonance(minf(6.0, float(hit_count) * 1.5))
	hit_confirm_timer = maxf(hit_confirm_timer, 0.16)


func on_echo_consumed(echo_position: Vector3) -> void:
	ghost = null
	ghost_frames.clear()
	echo_time_remaining = 0.0
	var hit_count := 0
	for candidate in get_tree().get_nodes_in_group("hostiles"):
		var enemy := candidate as Node3D
		if not is_instance_valid(enemy) or bool(enemy.get("is_defeated")):
			continue
		var offset := enemy.global_position - echo_position
		var horizontal_distance := Vector2(offset.x, offset.z).length()
		if horizontal_distance > 4.1 or absf(offset.y) > 2.1:
			continue
		if not enemy.has_method("take_damage"):
			continue
		enemy.call("take_damage", 22.0)
		if enemy.has_method("receive_melee_hit"):
			var push_direction := Vector3(offset.x, 0.0, offset.z).normalized()
			if push_direction.length_squared() < 0.01:
				push_direction = -global_transform.basis.z
			enemy.call("receive_melee_hit", push_direction, 7.2)
		hit_count += 1
	if hit_count > 0:
		_add_resonance(minf(12.0, float(hit_count) * 2.4))
		hit_confirm_timer = maxf(hit_confirm_timer, 0.24)
		_play_sfx("impact")
	_spawn_echo_burst(echo_position)


func _spawn_echo_burst(burst_position: Vector3) -> void:
	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	sphere.radial_segments = 8
	sphere.rings = 5
	burst.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.92, 0.86, 0.42)
	material.emission_enabled = true
	material.emission = Color(0.08, 0.9, 0.84)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.material_override = material
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(burst)
	burst.global_position = burst_position + Vector3.UP * 0.72
	var burst_tween := create_tween()
	burst_tween.set_parallel(true)
	burst_tween.tween_property(burst, "scale", Vector3(13.0, 8.0, 13.0), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	burst_tween.tween_property(burst, "transparency", 1.0, 0.34)
	burst_tween.chain().tween_callback(burst.queue_free)


func on_enemy_killed() -> void:
	_add_resonance(12.0)
	health = minf(100.0, health + 3.0)

func on_wave_cleared() -> void:
	health = minf(100.0, health + 8.0)
	_add_resonance(5.0)

func activate_afterimage() -> void:
	if afterimage_cooldown > 0.0 or snapshots.size() < 12:
		return

	var start_time := float(snapshots[0]["time"])
	var end_time := record_elapsed
	if end_time - start_time < 0.65:
		return

	ghost_frames = snapshots.duplicate(true)
	var last_frame_time := float(ghost_frames[ghost_frames.size() - 1]["time"])
	if end_time - last_frame_time > 0.001:
		ghost_frames.append({
			"time": end_time,
			"position": global_position,
			"yaw": rotation.y
		})

	ghost_clock = 0.0
	ghost_duration = end_time - start_time
	ghost_frame_index = 0
	echo_time_remaining = ghost_duration
	afterimage_cooldown = 8.5

	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = _create_echo_decoy()
	get_tree().current_scene.add_child(ghost)
	_update_ghost(0.0)
	_play_sfx("echo")

func _create_echo_decoy() -> Node3D:
	var echo := Node3D.new()
	echo.name = "AfterimageDecoy"
	echo.add_to_group("echo_decoy")

	var hologram := StandardMaterial3D.new()
	hologram.albedo_color = Color(0.1, 0.82, 0.8, 0.34)
	hologram.emission_enabled = true
	hologram.emission = Color(0.025, 0.42, 0.4)
	hologram.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hologram.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var bright := hologram.duplicate() as StandardMaterial3D
	bright.albedo_color = Color(0.42, 1.0, 0.94, 0.78)
	bright.emission = Color(0.12, 0.95, 0.86)

	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.22
	torso_mesh.height = 0.76
	torso_mesh.radial_segments = 6
	torso_mesh.rings = 3
	var torso := _add_echo_part(echo, torso_mesh, Vector3(0, 0.0, 0), hologram)
	torso.scale = Vector3(1.0, 1.0, 0.72)

	var chest_mesh := BoxMesh.new()
	chest_mesh.size = Vector3(0.48, 0.3, 0.13)
	_add_echo_part(echo, chest_mesh, Vector3(0, 0.16, -0.035), bright)

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.16
	head_mesh.height = 0.29
	head_mesh.radial_segments = 6
	head_mesh.rings = 4
	_add_echo_part(echo, head_mesh, Vector3(0, 0.53, 0), bright)

	var face_mesh := BoxMesh.new()
	face_mesh.size = Vector3(0.19, 0.035, 0.035)
	_add_echo_part(echo, face_mesh, Vector3(0, 0.54, -0.14), bright)

	for side in [-1.0, 1.0]:
		var shoulder_mesh := SphereMesh.new()
		shoulder_mesh.radius = 0.13
		shoulder_mesh.height = 0.2
		shoulder_mesh.radial_segments = 5
		shoulder_mesh.rings = 3
		_add_echo_part(echo, shoulder_mesh, Vector3(side * 0.27, 0.2, 0), hologram)

		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.065
		arm_mesh.height = 0.56
		arm_mesh.radial_segments = 5
		arm_mesh.rings = 3
		var arm := _add_echo_part(echo, arm_mesh, Vector3(side * 0.31, -0.08, 0), hologram)
		arm.rotation.z = -side * 0.12

		var hip_mesh := SphereMesh.new()
		hip_mesh.radius = 0.11
		hip_mesh.height = 0.18
		hip_mesh.radial_segments = 5
		hip_mesh.rings = 3
		_add_echo_part(echo, hip_mesh, Vector3(side * 0.12, -0.34, 0), bright)

		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.075
		leg_mesh.height = 0.58
		leg_mesh.radial_segments = 5
		leg_mesh.rings = 3
		var leg := _add_echo_part(echo, leg_mesh, Vector3(side * 0.13, -0.67, 0.015), hologram)
		leg.rotation.z = side * 0.045

	var spine_mesh := CylinderMesh.new()
	spine_mesh.top_radius = 0.035
	spine_mesh.bottom_radius = 0.055
	spine_mesh.height = 0.72
	spine_mesh.radial_segments = 5
	_add_echo_part(echo, spine_mesh, Vector3(0, 0.02, 0.13), bright)

	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.09
	marker_mesh.height = 0.18
	var marker_material := bright.duplicate() as StandardMaterial3D
	marker_material.albedo_color = Color(0.5, 1.0, 0.95, 0.9)
	marker_material.emission = Color(0.1, 0.95, 0.85)
	_add_echo_part(echo, marker_mesh, Vector3(0, 0.08, -0.16), marker_material)
	return echo

func _add_echo_part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _update_ghost(delta: float) -> void:
	if not is_instance_valid(ghost):
		if ghost != null:
			ghost = null
			ghost_frames.clear()
			echo_time_remaining = 0.0
		return
	if ghost_frames.is_empty():
		return

	ghost_clock += delta
	echo_time_remaining = maxf(0.0, ghost_duration - ghost_clock)
	var playback_time := ghost_clock + float(ghost_frames[0]["time"])

	while ghost_frame_index < ghost_frames.size() - 2 and float(ghost_frames[ghost_frame_index + 1]["time"]) < playback_time:
		ghost_frame_index += 1

	var frame_a: Dictionary = ghost_frames[ghost_frame_index]
	var frame_b: Dictionary = ghost_frames[mini(ghost_frame_index + 1, ghost_frames.size() - 1)]
	var time_a := float(frame_a["time"])
	var time_b := float(frame_b["time"])
	var blend := 0.0
	if time_b > time_a:
		blend = clampf((playback_time - time_a) / (time_b - time_a), 0.0, 1.0)

	var position_a: Vector3 = frame_a["position"]
	var position_b: Vector3 = frame_b["position"]
	ghost.global_position = position_a.lerp(position_b, blend)
	ghost.rotation.y = lerp_angle(float(frame_a["yaw"]), float(frame_b["yaw"]), blend)

	if ghost_clock >= ghost_duration:
		ghost.queue_free()
		ghost = null
		ghost_frames.clear()
		echo_time_remaining = 0.0

func damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	damage_feedback_timer = 1.0
	combo_count = 0
	combo_timer = 0.0

	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - 0.9)
		if overdrive_timer <= 0.0:
			_finish_overdrive()
	else:
		resonance = maxf(0.0, resonance - 22.0)
		resonance_decay_delay = 0.0

	_play_sfx("hurt")
	if health <= 0.0:
		get_tree().reload_current_scene()
