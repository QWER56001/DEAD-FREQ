extends CharacterBody3D

signal defeated

var health := 100.0
var max_health := 100.0
var move_speed := 4.2
var attack_damage := 9.0
var attack_interval := 0.9
var attack_timer := 0.45
var stagger_timer := 0.0
var bob_clock := 0.0
var player: CharacterBody3D
var core_material: StandardMaterial3D
var core_emission := Color(1.0, 0.055, 0.012)
var health_fill_material: StandardMaterial3D
var visual_root: Node3D
var health_bar_root: Node3D
var health_bar_fill: MeshInstance3D
var is_defeated := false

func configure_for_wave(wave: int) -> void:
	var pressure := maxi(0, wave - 1)
	max_health = 100.0 + float(pressure) * 7.0
	health = max_health
	move_speed = minf(4.0 + float(pressure) * 0.12, 5.2)
	attack_damage = minf(8.0 + float(pressure) * 0.65, 12.0)
	attack_interval = maxf(0.65, 0.95 - float(pressure) * 0.02)

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.46
	shape.height = 1.65
	collision.shape = shape
	add_child(collision)
	_build_body()
	_build_health_bar()
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
	_update_health_bar()

func _material(color: Color, glow: Color = Color.BLACK, roughness: float = 0.72) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
	return material

func _part(mesh: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = material
	visual_root.add_child(instance)
	return instance

func _build_body() -> void:
	visual_root = Node3D.new()
	visual_root.name = "SentinelVisual"
	add_child(visual_root)

	var shell := _material(Color(0.12, 0.15, 0.15))
	var shell_light := _material(Color(0.3, 0.31, 0.27))
	var black_metal := _material(Color(0.035, 0.045, 0.048))
	var warm_metal := _material(Color(0.3, 0.11, 0.075))
	core_material = _material(Color(0.85, 0.19, 0.065), core_emission, 0.35)

	# One continuous tapered shell gives the enemy a readable silhouette.
	var hull := CylinderMesh.new()
	hull.top_radius = 0.16
	hull.bottom_radius = 0.52
	hull.height = 1.2
	hull.radial_segments = 7
	_part(hull, Vector3(0, 0.0, 0), shell, Vector3(0.0, 0.0, 0.0))

	# Heavy lower collar and a top sensor crown.
	var collar := TorusMesh.new()
	collar.inner_radius = 0.34
	collar.outer_radius = 0.43
	collar.rings = 8
	collar.ring_segments = 6
	_part(collar, Vector3(0, -0.18, 0), black_metal)

	var crown := CylinderMesh.new()
	crown.top_radius = 0.11
	crown.bottom_radius = 0.22
	crown.height = 0.28
	crown.radial_segments = 7
	_part(crown, Vector3(0, 0.66, 0), shell_light)

	# Front-facing optical core: the obvious weak-point / aim target.
	var core_ring := TorusMesh.new()
	core_ring.inner_radius = 0.17
	core_ring.outer_radius = 0.22
	core_ring.rings = 8
	core_ring.ring_segments = 8
	_part(core_ring, Vector3(0, 0.12, -0.43), warm_metal, Vector3(PI / 2.0, 0, 0))

	var core := SphereMesh.new()
	core.radius = 0.155
	core.height = 0.31
	core.radial_segments = 8
	core.rings = 4
	_part(core, Vector3(0, 0.12, -0.46), core_material)

	# Three swept armor fins make a clear machine-like outline.
	for i in range(3):
		var angle := TAU * float(i) / 3.0
		var fin := BoxMesh.new()
		fin.size = Vector3(0.19, 0.68, 0.25)
		var fin_pos := Vector3(cos(angle) * 0.43, -0.12, sin(angle) * 0.43)
		_part(fin, fin_pos, shell_light, Vector3(0, -angle, -0.28))
		var strut := CylinderMesh.new()
		strut.top_radius = 0.035
		strut.bottom_radius = 0.06
		strut.height = 0.58
		strut.radial_segments = 5
		_part(strut, fin_pos + Vector3(0, -0.45, 0), black_metal, Vector3(0.0, -angle, -0.38))

	# Two small rear vents hint at a hovering drive system.
	for side in [-1.0, 1.0]:
		var vent := BoxMesh.new()
		vent.size = Vector3(0.14, 0.26, 0.3)
		_part(vent, Vector3(side * 0.18, -0.43, 0.28), warm_metal, Vector3(0.2, 0, side * 0.16))

func _build_health_bar() -> void:
	health_bar_root = Node3D.new()
	health_bar_root.name = "HealthBar"
	health_bar_root.position = Vector3(0, 1.35, 0)
	add_child(health_bar_root)

	var background := MeshInstance3D.new()
	var background_mesh := BoxMesh.new()
	background_mesh.size = Vector3(0.96, 0.09, 0.035)
	background.mesh = background_mesh
	background.material_override = _material(Color(0.018, 0.025, 0.025))
	health_bar_root.add_child(background)

	health_bar_fill = MeshInstance3D.new()
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(0.9, 0.045, 0.045)
	health_bar_fill.mesh = fill_mesh
	health_fill_material = _material(Color(0.24, 0.85, 0.48), Color(0.05, 0.22, 0.1))
	health_bar_fill.material_override = health_fill_material
	health_bar_fill.position = Vector3(0, 0, -0.026)
	health_bar_root.add_child(health_bar_fill)

func _update_health_bar() -> void:
	if not is_instance_valid(health_bar_fill):
		return
	var ratio := clampf(health / max_health, 0.0, 1.0)
	health_bar_fill.scale.x = maxf(0.001, ratio)
	health_bar_fill.position.x = -0.45 + 0.45 * ratio
	var low_health := Color(0.95, 0.16, 0.08)
	var high_health := Color(0.24, 0.85, 0.48)
	health_fill_material.albedo_color = low_health.lerp(high_health, ratio)
	health_fill_material.emission = health_fill_material.albedo_color * 0.22

func _get_target() -> Node3D:
	if is_instance_valid(player) and player.has_method("get_echo_target"):
		var echo_target = player.call("get_echo_target")
		if echo_target is Node3D and is_instance_valid(echo_target):
			if global_position.distance_to(echo_target.global_position) < 14.0:
				return echo_target
	return player

func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return

	bob_clock += delta
	visual_root.position.y = sin(bob_clock * 3.0) * 0.065
	visual_root.rotation.y += delta * 0.28

	var target := _get_target()
	if not is_instance_valid(target):
		return

	var is_echo := target != player
	var offset := target.global_position - global_position
	var distance := offset.length()

	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 28.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 28.0 * delta)
	elif distance > 1.7:
		var direction := offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_echo:
			attack_timer -= delta
			if attack_timer <= 0.0:
				attack_timer = attack_interval
				if player.has_method("damage"):
					player.call("damage", attack_damage)

	velocity.y = move_toward(velocity.y, 0.0, 20.0 * delta)
	move_and_slide()

	if is_instance_valid(health_bar_root) and is_instance_valid(player):
		health_bar_root.look_at(Vector3(player.global_position.x, health_bar_root.global_position.y, player.global_position.z), Vector3.UP)

func take_damage(amount: float) -> void:
	if is_defeated:
		return
	health = maxf(0.0, health - amount)
	stagger_timer = 0.14
	core_material.emission = Color(1.0, 0.72, 0.42)
	_update_health_bar()
	var tween := create_tween()
	tween.tween_property(core_material, "emission", core_emission, 0.18)
	if health <= 0.0:
		is_defeated = true
		defeated.emit()
		queue_free()
