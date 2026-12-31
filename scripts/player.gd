extends CharacterBody3D

const SPEED := 9.0
const JUMP_VELOCITY := 6.0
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
	add_child(camera)
	var gun := MeshInstance3D.new()
	var gun_mesh := BoxMesh.new()
	gun_mesh.size = Vector3(0.18, 0.16, 0.55)
	gun.mesh = gun_mesh
	gun.position = Vector3(0.32, -0.28, -0.55)
	var gun_mat := StandardMaterial3D.new()
	gun_mat.albedo_color = Color(0.18, 0.22, 0.21)
	gun.material_override = gun_mat
	camera.add_child(gun)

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
		velocity.y -= 19.0 * delta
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

func shoot() -> void:
	if fire_cooldown > 0.0:
		return
	fire_cooldown = 0.16 if resonance < 100.0 else 0.09
	var origin := camera.global_position
	var destination := origin + -camera.global_transform.basis.z * 80.0
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	query.exclude = [self]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(34.0)
		_add_resonance(10.0)
	else:
		_add_resonance(2.0)
	var flash := MeshInstance3D.new()
	var flash_mesh := BoxMesh.new()
	flash_mesh.size = Vector3(0.035, 0.035, 1.2)
	flash.mesh = flash_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.25, 0.08)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.08, 0.015)
	flash.material_override = material
	flash.global_position = origin + -camera.global_transform.basis.z
	flash.global_basis = camera.global_basis
	get_tree().current_scene.add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "scale", Vector3(0.01, 0.01, 0.01), 0.09)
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
