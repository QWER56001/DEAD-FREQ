extends CharacterBody3D

const SPEED := 9.0
const JUMP_VELOCITY := 6.4
const MOUSE_SENS := 0.0022
const RECORD_STEP := 0.06
const RECORD_TIME := 2.4

var health := 100.0
var resonance := 0.0
var dash_timer := 0.0
var afterimage_cooldown := 0.0
var record_clock := 0.0
var snapshots: Array[Dictionary] = []
var ghost: Node3D
var ghost_frames: Array[Dictionary] = []
var ghost_clock := 0.0
var camera: Camera3D
var pitch := 0.0
var fire_cooldown := 0.0
var weapon: Node3D
var weapon_home := Vector3(0.32, -0.28, -0.55)
var recoil := 0.0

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
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.55
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	return m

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
	var hot := _material(Color(0.7, 0.17, 0.07), Color(0.9, 0.055, 0.012))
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
	_weapon_part(coil, Vector3(0, -0.01, 0.16), hot)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		pitch = clamp(pitch - event.relative.y * MOUSE_SENS, -1.35, 1.35)
		camera.rotation.x = pitch
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shoot()
	if event.is_action_pressed("afterimage"):
		activate_afterimage()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if Input.is_action_just_pressed("dash") and dash_timer <= 0.0 and dir.length() > 0.1:
		dash_timer = 0.22
		velocity.x = dir.x * 23.0
		velocity.z = dir.z * 23.0
		_add_resonance(13.0)
	if dash_timer > 0.0:
		dash_timer -= delta
	else:
		velocity.x = move_toward(velocity.x, dir.x * SPEED, 38.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * SPEED, 38.0 * delta)
	move_and_slide()
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	afterimage_cooldown = maxf(0.0, afterimage_cooldown - delta)
	resonance = maxf(0.0, resonance - 5.0 * delta)
	recoil = move_toward(recoil, 0.0, delta * 4.5)
	if is_instance_valid(weapon):
		weapon.position = weapon_home + Vector3(0, recoil * 0.045, recoil * 0.12)
		camera.fov = lerpf(camera.fov, 94.0 if dash_timer > 0.0 else 88.0, delta * 8.0)
	_record(delta)
	_update_ghost(delta)

func _record(delta: float) -> void:
	record_clock += delta
	if record_clock < RECORD_STEP:
		return
	record_clock = 0.0
	snapshots.append({"position": global_position, "rotation": global_rotation})
	while snapshots.size() > int(RECORD_TIME / RECORD_STEP):
		snapshots.pop_front()

func _spawn_beam(from: Vector3, to: Vector3, color: Color, width: float, duration: float) -> void:
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, from.distance_to(to))
	beam.mesh = mesh
	var mat := _material(color, color)
	beam.material_override = mat
	get_tree().current_scene.add_child(beam)
	beam.global_position = (from + to) * 0.5
	beam.look_at(to, Vector3.UP)
	var tween := create_tween()
	tween.tween_property(beam, "transparency", 1.0, duration)
	tween.tween_callback(beam.queue_free)

func shoot() -> void:
	if fire_cooldown > 0.0:
		return
	fire_cooldown = 0.16 if resonance < 100.0 else 0.09
	recoil = 1.0
	var origin := camera.global_position
	var destination := origin + -camera.global_transform.basis.z * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [self]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end_point: Vector3 = hit.position if hit else destination
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(34.0)
		_add_resonance(10.0)
		_spawn_beam(origin, end_point, Color(1.0, 0.28, 0.09), 0.035, 0.12)
	else:
		_add_resonance(2.0)
		_spawn_beam(origin, end_point, Color(0.75, 0.22, 0.1), 0.018, 0.07)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.24, 0.08)
	flash.light_energy = 2.8
	flash.omni_range = 4.0
	flash.position = Vector3(0.32, -0.22, -1.0)
	camera.add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.055)
	tween.tween_callback(flash.queue_free)

func _add_resonance(amount: float) -> void:
	resonance = clampf(resonance + amount, 0.0, 100.0)

func activate_afterimage() -> void:
	if afterimage_cooldown > 0.0 or snapshots.size() < 12:
		return
	afterimage_cooldown = 7.0
	ghost_frames = snapshots.duplicate(true)
	ghost_clock = 0.0
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = Node3D.new()
	ghost.name = "Afterimage"
	var body := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.42
	capsule_mesh.height = 1.8
	body.mesh = capsule_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.85, 0.8, 0.42)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body.material_override = mat
	ghost.add_child(body)
	get_tree().current_scene.add_child(ghost)
	_add_resonance(18.0)

func _update_ghost(delta: float) -> void:
	if not is_instance_valid(ghost) or ghost_frames.is_empty():
		return
	ghost_clock += delta
	var index := mini(int(ghost_clock / RECORD_STEP), ghost_frames.size() - 1)
	var frame: Dictionary = ghost_frames[index]
	ghost.global_position = frame["position"]
	ghost.global_rotation = frame["rotation"]
	if ghost_clock >= RECORD_TIME:
		ghost.queue_free()
		ghost = null
		ghost_frames.clear()

func damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	resonance = maxf(0.0, resonance - 25.0)
	if health <= 0.0:
		get_tree().reload_current_scene()
