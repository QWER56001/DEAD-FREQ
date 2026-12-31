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
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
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
	material.roughness = 0.76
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

func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _build_body() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var armor := _material(Color(0.16, 0.19, 0.19))
	var edge := _material(Color(0.32, 0.34, 0.30))
	var dark := _material(Color(0.045, 0.055, 0.058))
	var core := _material(Color(0.78, 0.19, 0.075), Color(0.95, 0.045, 0.012))
	core_material = core

	# Compact torso with a single unmistakable glowing weak point.
	_part(visual_root, _box_mesh(Vector3(0.46, 0.58, 0.30)), Vector3(0, 0.08, 0), armor)
	_part(visual_root, _box_mesh(Vector3(0.58, 0.14, 0.34)), Vector3(0, 0.29, 0), edge)
	_part(visual_root, _box_mesh(Vector3(0.32, 0.22, 0.27)), Vector3(0, 0.52, -0.015), dark)
	_part(visual_root, _box_mesh(Vector3(0.23, 0.055, 0.035)), Vector3(0, 0.54, -0.16), core)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.13
	core_mesh.height = 0.26
	_part(visual_root, core_mesh, Vector3(0, 0.05, -0.19), core)

	# Shoulder pivots make the silhouette readable and allow a simple gait.
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.34, 0.23, 0)
	visual_root.add_child(left_arm)
	_part(left_arm, _box_mesh(Vector3(0.17, 0.43, 0.19)), Vector3(0, -0.22, 0), armor, Vector3(0, 0, -0.12))
	_part(left_arm, _box_mesh(Vector3(0.19, 0.13, 0.22)), Vector3(0, -0.46, -0.015), edge)
	_part(left_arm, _box_mesh(Vector3(0.055, 0.18, 0.055)), Vector3(-0.045, -0.59, -0.07), dark, Vector3(-0.2, 0, -0.12))

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.34, 0.23, 0)
	visual_root.add_child(right_arm)
	_part(right_arm, _box_mesh(Vector3(0.17, 0.43, 0.19)), Vector3(0, -0.22, 0), armor, Vector3(0, 0, 0.12))
	_part(right_arm, _box_mesh(Vector3(0.19, 0.13, 0.22)), Vector3(0, -0.46, -0.015), edge)
	_part(right_arm, _box_mesh(Vector3(0.055, 0.18, 0.055)), Vector3(0.045, -0.59, -0.07), dark, Vector3(-0.2, 0, 0.12))

	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.14, -0.23, 0)
	visual_root.add_child(left_leg)
	_part(left_leg, _box_mesh(Vector3(0.17, 0.55, 0.19)), Vector3(0, -0.26, 0), dark)
	_part(left_leg, _box_mesh(Vector3(0.22, 0.11, 0.31)), Vector3(0, -0.56, -0.055), edge)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.14, -0.23, 0)
	visual_root.add_child(right_leg)
	_part(right_leg, _box_mesh(Vector3(0.17, 0.55, 0.19)), Vector3(0, -0.26, 0), dark)
	_part(right_leg, _box_mesh(Vector3(0.22, 0.11, 0.31)), Vector3(0, -0.56, -0.055), edge)

	# The rear exhaust spine breaks the otherwise human outline.
	for i in range(3):
		_part(visual_root, _box_mesh(Vector3(0.13, 0.12, 0.13)), Vector3(0, 0.22 - float(i) * 0.19, 0.22), dark)

func _build_health_bar() -> void:
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0, 1.02, 0)
	add_child(bar_root)

	var background_material := _material(Color(0.025, 0.03, 0.032))
	background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	background_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var fill_material := _material(Color(0.9, 0.19, 0.09), Color(0.28, 0.025, 0.008))
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var background_mesh := QuadMesh.new()
	background_mesh.size = Vector2(0.82, 0.085)
	var background := MeshInstance3D.new()
	background.mesh = background_mesh
	background.material_override = background_material
	bar_root.add_child(background)

	var fill_mesh := QuadMesh.new()
	fill_mesh.size = Vector2(0.76, 0.045)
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
	health_fill.position.x = -0.38 * (1.0 - ratio)

func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return

	anim_time += delta
	if is_instance_valid(visual_root):
		visual_root.position.y = 0.025 * sin(anim_time * 8.0)
		left_arm.rotation.x = sin(anim_time * 7.0) * 0.28
		right_arm.rotation.x = -sin(anim_time * 7.0) * 0.28
		left_leg.rotation.x = -sin(anim_time * 7.0) * 0.22
		right_leg.rotation.x = sin(anim_time * 7.0) * 0.22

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
	elif distance > 1.25:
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
		core_material.emission = Color(1.0, 0.7, 0.35)
		var flash := create_tween()
		flash.tween_property(core_material, "emission", Color(0.95, 0.045, 0.012), 0.17)
	if health <= 0.0:
		is_defeated = true
		defeated.emit()
		queue_free()
