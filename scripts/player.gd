extends CharacterBody3D

const SPEED := 9.0
const JUMP_VELOCITY := 6.4
const MOUSE_SENS := 0.0022
const RECORD_STEP := 0.06
const RECORD_TIME := 2.4

var health := 100.0
var resonance := 0.0
var combo_count := 0
var combo_timer := 0.0
var resonance_decay_delay := 0.0
var overdrive_timer := 0.0

var dash_timer := 0.0
var dash_cooldown := 0.0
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

var aiming_at_enemy := false
var aim_target_health := 0.0
var aim_target_max_health := 0.0
var aim_target_distance := 0.0
var aim_target_warning := false
var hit_confirm_timer := 0.0
var damage_feedback_timer := 0.0

var camera: Camera3D
var pitch := 0.0
var fire_cooldown := 0.0
var weapon: Node3D
var weapon_home := Vector3(0.32, -0.28, -0.55)
var recoil := 0.0
var move_animation_time := 0.0
var camera_base_position := Vector3(0, 0.55, 0)
var coil_material: StandardMaterial3D
var parry_ring: MeshInstance3D
var parry_ring_material: StandardMaterial3D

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

func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material

func _weapon_part(mesh: Mesh, pos: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.material_override = material
	weapon.add_child(part)

func _build_weapon() -> void:
	weapon = Node3D.new()
	weapon.name = "ResonanceCarbine"
	weapon.position = weapon_home
	camera.add_child(weapon)
	var dark := _material(Color(0.055, 0.07, 0.075))
	var shell := _material(Color(0.18, 0.22, 0.21))
	var edge := _material(Color(0.34, 0.36, 0.32))
	var rubber := _material(Color(0.035, 0.04, 0.042))
	coil_material = _material(Color(0.62, 0.16, 0.065), Color(0.95, 0.07, 0.018))

	# Main receiver and separate upper rail form a compact, readable profile.
	var receiver := BoxMesh.new()
	receiver.size = Vector3(0.22, 0.19, 0.52)
	_weapon_part(receiver, Vector3.ZERO, dark)
	var upper_housing := BoxMesh.new()
	upper_housing.size = Vector3(0.19, 0.09, 0.38)
	_weapon_part(upper_housing, Vector3(0, 0.115, -0.045), shell)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.08, 0.035, 0.31)
	_weapon_part(rail, Vector3(0, 0.18, -0.045), edge)

	# Barrel, two muzzle collars and a recessed emitter.
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.048
	barrel.bottom_radius = 0.062
	barrel.height = 0.56
	barrel.radial_segments = 8
	var barrel_part := MeshInstance3D.new()
	barrel_part.mesh = barrel
	barrel_part.rotation.x = PI / 2.0
	barrel_part.position = Vector3(0, 0.005, -0.39)
	barrel_part.material_override = edge
	weapon.add_child(barrel_part)

	var muzzle := BoxMesh.new()
	muzzle.size = Vector3(0.25, 0.17, 0.13)
	_weapon_part(muzzle, Vector3(0, 0.01, -0.67), shell)
	var muzzle_ring := TorusMesh.new()
	muzzle_ring.inner_radius = 0.065
	muzzle_ring.outer_radius = 0.09
	muzzle_ring.rings = 20
	muzzle_ring.ring_segments = 6
	var muzzle_ring_part := MeshInstance3D.new()
	muzzle_ring_part.mesh = muzzle_ring
	muzzle_ring_part.position = Vector3(0, 0.01, -0.745)
	muzzle_ring_part.material_override = coil_material
	weapon.add_child(muzzle_ring_part)

	# A visible side-mounted capacitor gives the weapon its own visual identity.
	var capacitor := CylinderMesh.new()
	capacitor.top_radius = 0.07
	capacitor.bottom_radius = 0.07
	capacitor.height = 0.31
	capacitor.radial_segments = 6
	var capacitor_part := MeshInstance3D.new()
	capacitor_part.mesh = capacitor
	capacitor_part.rotation.z = PI / 2.0
	capacitor_part.position = Vector3(0.16, -0.015, 0.025)
	capacitor_part.material_override = dark
	weapon.add_child(capacitor_part)
	var capacitor_core := CylinderMesh.new()
	capacitor_core.top_radius = 0.035
	capacitor_core.bottom_radius = 0.035
	capacitor_core.height = 0.27
	capacitor_core.radial_segments = 6
	var capacitor_core_part := MeshInstance3D.new()
	capacitor_core_part.mesh = capacitor_core
	capacitor_core_part.rotation.z = PI / 2.0
	capacitor_core_part.position = Vector3(0.17, -0.015, 0.025)
	capacitor_core_part.material_override = coil_material
	weapon.add_child(capacitor_core_part)

	# Heat sinks sit along both sides of the barrel.
	for side in [-1.0, 1.0]:
		var side_rail := BoxMesh.new()
		side_rail.size = Vector3(0.045, 0.075, 0.32)
		_weapon_part(side_rail, Vector3(side * 0.125, 0.025, -0.23), edge)
		for i in range(3):
			var vent := BoxMesh.new()
			vent.size = Vector3(0.018, 0.035, 0.055)
			_weapon_part(vent, Vector3(side * 0.151, 0.027, -0.34 + float(i) * 0.085), rubber)

	# Grip and lower receiver.
	var grip := BoxMesh.new()
	grip.size = Vector3(0.13, 0.24, 0.16)
	_weapon_part(grip, Vector3(0, -0.19, 0.12), rubber)
	var base_plate := BoxMesh.new()
	base_plate.size = Vector3(0.18, 0.055, 0.24)
	_weapon_part(base_plate, Vector3(0, -0.22, 0.1), edge)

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
		camera.rotation.x = pitch
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shoot()
	if event.is_action_pressed("afterimage"):
		activate_afterimage()
	if event.is_action_pressed("parry"):
		begin_parry()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		begin_parry()

func _physics_process(delta: float) -> void:
	record_elapsed += delta

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0 and direction.length() > 0.1:
		dash_timer = 0.2
		dash_cooldown = 0.95
		velocity.x = direction.x * 23.0
		velocity.z = direction.z * 23.0
		_add_resonance(5.0)

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
	else:
		velocity.x = move_toward(velocity.x, direction.x * SPEED, 38.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * SPEED, 38.0 * delta)

	move_and_slide()

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	afterimage_cooldown = maxf(0.0, afterimage_cooldown - delta)
	parry_window_timer = maxf(0.0, parry_window_timer - delta)
	parry_cooldown_timer = maxf(0.0, parry_cooldown_timer - delta)
	parry_success_timer = maxf(0.0, parry_success_timer - delta)
	hit_confirm_timer = maxf(0.0, hit_confirm_timer - delta)
	_update_parry_visual(delta)
	damage_feedback_timer = maxf(0.0, damage_feedback_timer - delta)
	_update_resonance(delta)
	_update_aim_target()

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horizontal_speed > 0.65:
		move_animation_time += delta * clampf(horizontal_speed / SPEED, 0.3, 1.3) * 8.0
	var move_factor := clampf(horizontal_speed / SPEED, 0.0, 1.0) if is_on_floor() else 0.0
	var bob_offset := Vector3(sin(move_animation_time * 0.5) * 0.018, absf(sin(move_animation_time)) * 0.028, 0.0) * move_factor
	camera.position = camera.position.lerp(camera_base_position + bob_offset, delta * 12.0)

	recoil = move_toward(recoil, 0.0, delta * 4.5)
	if is_instance_valid(weapon):
		var sway := Vector3(sin(move_animation_time * 0.5) * 0.014, -absf(sin(move_animation_time)) * 0.018, 0.0) * move_factor
		weapon.position = weapon_home + sway + Vector3(0, recoil * 0.045, recoil * 0.12)
		if is_instance_valid(coil_material) and overdrive_timer <= 0.0:
			var idle_pulse := 0.82 + 0.18 * sin(record_elapsed * 4.5)
			coil_material.emission = Color(0.95, 0.07, 0.018) * idle_pulse
		var parry_tilt := 0.0
		if parry_window_timer > 0.0:
			parry_tilt = 0.12
		elif parry_success_timer > 0.0:
			parry_tilt = -0.18
		weapon.rotation.z = lerpf(weapon.rotation.z, parry_tilt + sin(move_animation_time * 0.5) * 0.018 * move_factor, delta * 14.0)
		weapon.rotation.x = lerpf(weapon.rotation.x, recoil * 0.16, delta * 16.0)
		var target_fov := 95.0 if dash_timer > 0.0 else (91.0 if overdrive_timer > 0.0 else 88.0)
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
	if fire_cooldown > 0.0:
		return

	var is_overdrive := overdrive_timer > 0.0
	fire_cooldown = 0.105 if is_overdrive else 0.19
	recoil = 1.0

	var origin := camera.global_position
	var direction := (-camera.global_transform.basis.z).normalized()
	var destination := origin + direction * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end_point: Vector3 = hit["position"] if not hit.is_empty() else destination

	if not hit.is_empty() and hit["collider"].has_method("take_damage"):
		hit["collider"].call("take_damage", 43.0 if is_overdrive else 34.0)
		_register_combo()
		_add_resonance(7.0 + minf(float(combo_count), 9.0) * 1.25)
		_spawn_beam(origin, end_point, Color(1.0, 0.32, 0.1), 0.04, 0.13)
		hit_confirm_timer = 0.14
	else:
		combo_count = 0
		combo_timer = 0.0
		_spawn_beam(origin, end_point, Color(0.75, 0.22, 0.1), 0.018, 0.075)

	var muzzle_flash := OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.24, 0.08)
	muzzle_flash.light_energy = 2.8
	muzzle_flash.omni_range = 4.0
	muzzle_flash.position = Vector3(0.32, -0.22, -1.0)
	camera.add_child(muzzle_flash)
	var flash_tween := create_tween()
	flash_tween.tween_property(muzzle_flash, "light_energy", 0.0, 0.055)
	flash_tween.tween_callback(muzzle_flash.queue_free)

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

func has_active_echo() -> bool:
	return is_instance_valid(ghost)

func begin_parry() -> void:
	if parry_cooldown_timer > 0.0 or parry_window_timer > 0.0:
		return
	parry_window_timer = 0.23
	parry_cooldown_timer = 1.35

func resolve_parry(attacker: Node3D) -> bool:
	if parry_window_timer <= 0.0:
		return false
	parry_window_timer = 0.0
	parry_success_timer = 0.42
	_add_resonance(12.0)
	if is_instance_valid(attacker) and attacker.has_method("on_parried"):
		attacker.call("on_parried")
	return true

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

func _create_echo_decoy() -> Node3D:
	var echo := Node3D.new()
	echo.name = "AfterimageDecoy"
	echo.add_to_group("echo_decoy")

	var hologram := StandardMaterial3D.new()
	hologram.albedo_color = Color(0.1, 0.82, 0.8, 0.38)
	hologram.emission_enabled = true
	hologram.emission = Color(0.025, 0.42, 0.4)
	hologram.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hologram.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.42, 0.68, 0.24)
	_add_echo_part(echo, torso_mesh, Vector3(0, 0.02, 0), hologram)

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.28, 0.24, 0.25)
	_add_echo_part(echo, head_mesh, Vector3(0, 0.49, 0), hologram)

	for side in [-1.0, 1.0]:
		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(0.14, 0.58, 0.16)
		_add_echo_part(echo, arm_mesh, Vector3(side * 0.3, -0.06, 0), hologram)
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.16, 0.56, 0.18)
		_add_echo_part(echo, leg_mesh, Vector3(side * 0.13, -0.58, 0), hologram)

	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.11
	marker_mesh.height = 0.22
	var marker_material := hologram.duplicate() as StandardMaterial3D
	marker_material.albedo_color = Color(0.5, 1.0, 0.95, 0.85)
	marker_material.emission = Color(0.1, 0.95, 0.85)
	_add_echo_part(echo, marker_mesh, Vector3(0, 0.08, -0.145), marker_material)
	return echo

func _add_echo_part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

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

	if health <= 0.0:
		get_tree().reload_current_scene()
