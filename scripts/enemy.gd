extends CharacterBody3D

signal defeated

var max_health := 100.0
var health := 100.0
var move_speed := 4.2
var attack_damage := 9.0
var attack_interval := 0.9
var attack_timer := 0.45
var stagger_timer := 0.0
var player: CharacterBody3D

var core_material: StandardMaterial3D
var health_fill: MeshInstance3D
var visual_root: Node3D
var orbit_root: Node3D
var anim_time := 0.0
var is_defeated := false

func configure_for_wave(wave: int) -> void:
	var pressure := maxi(0, wave - 1)
	max_health = 100.0 + float(pressure) * 8.0
	health = max_health
	move_speed = minf(4.2 + float(pressure) * 0.13, 5.4)
	attack_damage = minf(9.0 + float(pressure) * 0.8, 14.0)
	attack_interval = maxf(0.58, 0.9 - float(pressure) * 0.025)

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.62
	collision.shape = shape
	add_child(collision)
	_build_body()
	_build_health_bar()
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D

func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.68
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _build_body() -> void:
	visual_root = Node3D.new()
	visual_root.position.y = 0.16
	add_child(visual_root)

	var shell := _material(Color(0.12, 0.16, 0.17))
	var armor := _material(Color(0.29, 0.31, 0.28))
	var dark := _material(Color(0.035, 0.045, 0.05))
	var cable := _material(Color(0.2, 0.095, 0.07))
	core_material = _material(Color(0.85, 0.2, 0.07), Color(1.0, 0.045, 0.008))

	# Central floating shell.
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.23
	shell_mesh.bottom_radius = 0.4
	shell_mesh.height = 0.82
	shell_mesh.radial_segments = 6
	_part(visual_root, shell_mesh, Vector3(0, 0.22, 0), shell)

	# The front lens is the visual weak point: one bright, easy-to-track target.
	var lens_socket := _part(visual_root, _box(Vector3(0.34, 0.34, 0.12)), Vector3(0, 0.22, -0.27), dark)
	lens_socket.rotation.z = PI / 4.0
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.16
	lens_mesh.height = 0.22
	_part(visual_root, lens_mesh, Vector3(0, 0.22, -0.36), core_material)

	var visor := _box(Vector3(0.34, 0.045, 0.035))
	_part(visual_root, visor, Vector3(0, 0.47, -0.24), armor)

	# Three armored vanes orbit the shell. Their motion makes the enemy readable in peripheral vision.
	orbit_root = Node3D.new()
	orbit_root.position = Vector3(0, 0.2, 0)
	visual_root.add_child(orbit_root)

	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var fin_pivot := Node3D.new()
		fin_pivot.rotation.y = angle
		orbit_root.add_child(fin_pivot)
		_part(fin_pivot, _box(Vector3(0.16, 0.68, 0.12)), Vector3(0.47, 0.02, 0), armor, Vector3(0, 0, -0.24))
		_part(fin_pivot, _box(Vector3(0.21, 0.12, 0.16)), Vector3(0.47, -0.3, 0), shell)
		_part(fin_pivot, _box(Vector3(0.045, 0.31, 0.045)), Vector3(0.47, -0.02, -0.075), cable)

	# Three hanging tendrils give it a biomechanical underside without making it humanoid.
	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var tendril := CylinderMesh.new()
		tendril.top_radius = 0.025
		tendril.bottom_radius = 0.075
		tendril.height = 0.58
		tendril.radial_segments = 5
		var point := Vector3(cos(angle) * 0.2, -0.48, sin(angle) * 0.2)
		var strand := _part(visual_root, tendril, point, cable)
		strand.rotation.z = cos(angle) * 0.18
		strand.rotation.x = sin(angle) * 0.18

	# Small top antenna and a rear counterweight.
	_part(visual_root, _box(Vector3(0.07, 0.27, 0.07)), Vector3(0, 0.75, 0), dark)
	var antenna_tip := SphereMesh.new()
	antenna_tip.radius = 0.07
	antenna_tip.height = 0.14
	_part(visual_root, antenna_tip, Vector3(0, 0.91, 0), core_material)
	_part(visual_root, _box(Vector3(0.18, 0.23, 0.16)), Vector3(0, 0.08, 0.32), dark)

func _build_health_bar() -> void:
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0, 1.43, 0)
	add_child(bar_root)

	var background_material := _material(Color(0.02, 0.025, 0.027))
	background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	background_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var fill_material := _material(Color(0.92, 0.2, 0.08), Color(0.34, 0.025, 0.008))
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var background_mesh := QuadMesh.new()
	background_mesh.size = Vector2(0.9, 0.09)
	var background := MeshInstance3D.new()
	background.mesh = background_mesh
	background.material_override = background_material
	bar_root.add_child(background)

	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(0.84, 0.05)
	health_fill = MeshInstance3D.new()
	health_fill.mesh = fill_mesh
	health_fill.material_override = fill_material
	health_fill.position = Vector3(0, 0, 0.008)
	bar_root.add_child(health_fill)
	_update_health_bar()

func _update_health_bar() -> void:
	if not is_instance_valid(health_fill):
		return
	var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	health_fill.scale.x = ratio
	health_fill.position.x = -0.42 * (1.0 - ratio)

func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return

	anim_time += delta
	if is_instance_valid(visual_root):
		visual_root.position.y = 0.16 + sin(anim_time * 2.8) * 0.075
	if is_instance_valid(orbit_root):
		orbit_root.rotation.y += delta * 0.82

	var target: Node3D = player
	var echo := get_tree().get_first_node_in_group("echo_decoy") as Node3D
	if is_instance_valid(echo):
		var echo_distance := global_position.distance_to(echo.global_position)
		var player_distance := global_position.distance_to(player.global_position)
		if echo_distance < 17.0 and echo_distance < player_distance + 6.0:
			target = echo

	var offset := target.global_position - global_position
	var distance := offset.length()

	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	elif distance > 1.3:
		var direction := offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if target.is_in_group("echo_decoy"):
			target.queue_free()
			stagger_timer = 0.35
		else:
			attack_timer -= delta
			if attack_timer <= 0.0:
				attack_timer = attack_interval
				if player.has_method("damage"):
					player.call("damage", attack_damage)

	velocity.y -= 20.0 * delta
	move_and_slide()

func take_damage(amount: float) -> void:
	if is_defeated:
		return
	health = maxf(0.0, health - amount)
	stagger_timer = 0.11
	_update_health_bar()
	if is_instance_valid(core_material):
		core_material.emission = Color(1.0, 0.72, 0.42)
		var flash := create_tween()
		flash.tween_property(core_material, "emission", Color(1.0, 0.045, 0.008), 0.17)
	if health <= 0.0:
		is_defeated = true
		defeated.emit()
		queue_free()
