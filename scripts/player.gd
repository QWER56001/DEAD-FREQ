extends CharacterBody3D

const SPEED := 9.0
const JUMP_VELOCITY := 6.4
const MOUSE_SENS := 0.0022
const RECORD_STEP := 0.06
const RECORD_TIME := 2.4

var health := 100.0
var hurt_cooldown := 0.0
var damage_feedback_timer := 0.0
var hit_confirm_timer := 0.0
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
var shot_history: Array[Dictionary] = []

var ghost: Node3D
var ghost_frames: Array[Dictionary] = []
var ghost_shots: Array[Dictionary] = []
var ghost_clock := 0.0
var ghost_duration := 0.0
var ghost_frame_index := 0
var ghost_shot_index := 0

var camera: Camera3D
var pitch := 0.0
var fire_cooldown := 0.0
var aim_check_clock := 0.0
var aiming_at_enemy := false
var aim_target_health := 0.0
var aim_target_max_health := 0.0
var weapon: Node3D
var weapon_home := Vector3(0.32, -0.28, -0.55)
var recoil := 0.0
var coil_material: StandardMaterial3D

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
	weapon.position = weapon_home
	camera.add_child(weapon)
	var dark := _material(Color(0.075, 0.09, 0.09))
	var metal := _material(Color(0.28, 0.31, 0.29))
	coil_material = _material(Color(0.7, 0.17, 0.07), Color(0.9, 0.055, 0.012))
	var receiver := BoxMesh.new()
	receiver.size = Vector3(0.2, 0.18, 0.48)
	_weapon_part(receiver, Vector3.ZERO, dark)
	var top := BoxMesh.new()
	top.size = Vector3(0.11, 0.07, 0.32)
	_weapon_part(top, Vector3(0, 0.12, -0.08), metal)
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.045
	barrel.bottom_radius = 0.055
	barrel.height = 0.48
	var barrel_part := MeshInstance3D.new()
	barrel_part.mesh = barrel
	barrel_part.rotation.x = PI / 2.0
	barrel_part.position = Vector3(0, 0.01, -0.43)
	barrel_part.material_override = metal
	weapon.add_child(barrel_part)
	var grip := BoxMesh.new()
	grip.size = Vector3(0.12, 0.23, 0.14)
	_weapon_part(grip, Vector3(0, -0.18, 0.12), dark)
	var coil := BoxMesh.new()
	coil.size = Vector3(0.22, 0.055, 0.16)
	_weapon_part(coil, Vector3(0, -0.01, 0.16), coil_material)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, -1.35, 1.35)
		camera.rotation.x = pitch
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shoot()
	if event.is_action_pressed("afterimage"):
		activate_afterimage()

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
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	damage_feedback_timer = maxf(0.0, damage_feedback_timer - delta)
	hit_confirm_timer = maxf(0.0, hit_confirm_timer - delta)
	_update_resonance(delta)
	recoil = move_toward(recoil, 0.0, delta * 4.5)
	if is_instance_valid(weapon):
		weapon.position = weapon_home + Vector3(0, recoil * 0.045, recoil * 0.12)
		camera.fov = lerpf(camera.fov, 95.0 if dash_timer > 0.0 else (91.0 if overdrive_timer > 0.0 else 88.0), delta * 8.0)
	_record(delta)
	_update_ghost(delta)
	aim_check_clock += delta
	if aim_check_clock >= 0.08:
		aim_check_clock = 0.0
		_update_aim_feedback()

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
	if not snapshots.is_empty():
		var oldest_time := float(snapshots[0]["time"])
		while not shot_history.is_empty() and float(shot_history[0]["time"]) < oldest_time:
			shot_history.pop_front()

func _record_shot(origin: Vector3, direction: Vector3) -> void:
	shot_history.append({
		"time": record_elapsed,
		"origin": origin,
		"direction": direction
	})
	while shot_history.size() > 48:
		shot_history.pop_front()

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
	_record_shot(origin, direction)
	var destination := origin + direction * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end_point: Vector3 = hit["position"] if not hit.is_empty() else destination
	if not hit.is_empty() and hit["collider"].has_method("take_damage"):
		hit["collider"].call("take_damage", 43.0 if is_overdrive else 34.0)
		hit_confirm_timer = 0.16
		_register_combo()
		_add_resonance(7.0 + minf(float(combo_count), 9.0) * 1.25)
		_spawn_beam(origin, end_point, Color(1.0, 0.32, 0.1), 0.04, 0.13)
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

 
func _update_aim_feedback() -> void:
	aiming_at_enemy = false
	aim_target_health = 0.0
	aim_target_max_health = 0.0
	if not is_instance_valid(camera):
		return
	var origin := camera.global_position
	var destination := origin + -camera.global_transform.basis.z * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider = hit["collider"]
	if collider.has_method("take_damage"):
		aiming_at_enemy = true
		aim_target_health = float(collider.get("health"))
		aim_target_max_health = float(collider.get("max_health"))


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
	_register_combo()
	_add_resonance(15.0)
	health = minf(100.0, health + 2.0)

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
	ghost_shots.clear()
	for shot in shot_history:
		var shot_time := float(shot["time"])
		if shot_time >= start_time:
			ghost_shots.append({
				"at": shot_time - start_time,
				"origin": shot["origin"],
				"direction": shot["direction"]
			})
	ghost_clock = 0.0
	ghost_duration = end_time - start_time
	ghost_frame_index = 0
	ghost_shot_index = 0
	afterimage_cooldown = 8.5
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = _create_ghost()
	get_tree().current_scene.add_child(ghost)
	_add_resonance(8.0)

func _create_ghost() -> Node3D:
	var echo := Node3D.new()
	echo.name = "Afterimage"

	var translucent := StandardMaterial3D.new()
	translucent.albedo_color = Color(0.08, 0.72, 0.72, 0.42)
	translucent.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	translucent.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	translucent.emission_enabled = true
	translucent.emission = Color(0.015, 0.28, 0.28)

	var core_material := StandardMaterial3D.new()
	core_material.albedo_color = Color(0.35, 1.0, 0.92)
	core_material.emission_enabled = true
	core_material.emission = Color(0.05, 0.9, 0.82)
	core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var torso := CapsuleMesh.new()
	torso.radius = 0.27
	torso.height = 0.92
	_add_echo_part(echo, torso, Vector3(0, 0.08, 0), translucent)

	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	_add_echo_part(echo, head, Vector3(0, 0.72, 0), translucent)

	var shoulders := BoxMesh.new()
	shoulders.size = Vector3(0.7, 0.16, 0.2)
	_add_echo_part(echo, shoulders, Vector3(0, 0.34, 0), translucent)

	var pelvis := BoxMesh.new()
	pelvis.size = Vector3(0.38, 0.25, 0.22)
	_add_echo_part(echo, pelvis, Vector3(0, -0.42, 0), translucent)

	for side in [-1.0, 1.0]:
		var arm := BoxMesh.new()
		arm.size = Vector3(0.13, 0.55, 0.14)
		_add_echo_part(echo, arm, Vector3(side * 0.38, -0.02, 0), translucent, Vector3(0, 0, side * -0.12))
		var leg := BoxMesh.new()
		leg.size = Vector3(0.16, 0.62, 0.17)
		_add_echo_part(echo, leg, Vector3(side * 0.14, -0.82, 0), translucent, Vector3(0, 0, side * 0.04))

	var core := SphereMesh.new()
	core.radius = 0.12
	core.height = 0.24
	_add_echo_part(echo, core, Vector3(0, 0.15, -0.25), core_material)

	var halo := TorusMesh.new()
	halo.inner_radius = 0.36
	halo.outer_radius = 0.4
	halo.rings = 8
	halo.ring_segments = 8
	_add_echo_part(echo, halo, Vector3(0, -0.92, 0), core_material)

	return echo

func _add_echo_part(parent: Node3D, mesh: Mesh, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = position
	part.rotation = rotation
	part.material_override = material
	parent.add_child(part)

func get_echo_target() -> Node3D:
	if is_instance_valid(ghost):
		return ghost
	return null

func has_active_echo() -> bool:
	return is_instance_valid(ghost)

func _fire_echo_shot(origin: Vector3, direction: Vector3) -> void:
	var destination := origin + direction.normalized() * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end_point: Vector3 = hit["position"] if not hit.is_empty() else destination
	if not hit.is_empty() and hit["collider"].has_method("take_damage"):
		hit["collider"].call("take_damage", 16.0)
	_spawn_beam(origin, end_point, Color(0.1, 0.95, 0.9), 0.027, 0.18)

func _update_ghost(delta: float) -> void:
	if not is_instance_valid(ghost) or ghost_frames.is_empty():
		return
	ghost_clock += delta
	while ghost_shot_index < ghost_shots.size():
		var shot: Dictionary = ghost_shots[ghost_shot_index]
		if float(shot["at"]) > ghost_clock:
			break
		_fire_echo_shot(shot["origin"], shot["direction"])
		ghost_shot_index += 1
	while ghost_frame_index < ghost_frames.size() - 2 and float(ghost_frames[ghost_frame_index + 1]["time"]) < ghost_clock + float(ghost_frames[0]["time"]):
		ghost_frame_index += 1
	var frame_a: Dictionary = ghost_frames[ghost_frame_index]
	var frame_b: Dictionary = ghost_frames[mini(ghost_frame_index + 1, ghost_frames.size() - 1)]
	var time_a := float(frame_a["time"])
	var time_b := float(frame_b["time"])
	var blend := 0.0
	if time_b > time_a:
		blend = clampf((ghost_clock + float(ghost_frames[0]["time"]) - time_a) / (time_b - time_a), 0.0, 1.0)
	var position_a: Vector3 = frame_a["position"]
	var position_b: Vector3 = frame_b["position"]
	ghost.global_position = position_a.lerp(position_b, blend)
	ghost.rotation.y = lerp_angle(float(frame_a["yaw"]), float(frame_b["yaw"]), blend)
	if ghost_clock >= ghost_duration:
		ghost.queue_free()
		ghost = null
		ghost_frames.clear()
		ghost_shots.clear()

func damage(amount: float) -> void:
	if hurt_cooldown > 0.0:
		return
	hurt_cooldown = 0.28
	damage_feedback_timer = 0.2
	health = maxf(0.0, health - amount)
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
