extends CharacterBody3D

signal defeated

var health := 100.0
var move_speed := 4.2
var attack_damage := 9.0
var attack_interval := 0.9
var attack_timer := 0.45
var stagger_timer := 0.0
var player: CharacterBody3D
var core_material: StandardMaterial3D
var core_emission := Color(1.0, 0.055, 0.012)
var is_defeated := false

func configure_for_wave(wave: int) -> void:
	var pressure := maxi(0, wave - 1)
	health = 100.0 + float(pressure) * 8.0
	move_speed = minf(4.2 + float(pressure) * 0.13, 5.4)
	attack_damage = minf(9.0 + float(pressure) * 0.8, 14.0)
	attack_interval = maxf(0.58, 0.9 - float(pressure) * 0.025)

func _ready() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.7
	collision.shape = shape
	add_child(collision)
	_build_body()
	player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D

func _material(color: Color, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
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
	add_child(instance)
	return instance

func _build_body() -> void:
	var shell := _material(Color(0.19, 0.16, 0.14))
	var dark := _material(Color(0.055, 0.065, 0.065))
	var bone := _material(Color(0.43, 0.37, 0.29))
	core_material = _material(Color(0.8, 0.16, 0.055), core_emission)
	var torso := CapsuleMesh.new()
	torso.radius = 0.38
	torso.height = 1.48
	_part(torso, Vector3(0, 0.0, 0), shell, Vector3(0.12, 0, 0.08))
	var chest := SphereMesh.new()
	chest.radius = 0.31
	chest.height = 0.62
	_part(chest, Vector3(0, 0.28, -0.27), dark)
	var core := SphereMesh.new()
	core.radius = 0.14
	core.height = 0.28
	_part(core, Vector3(0, 0.3, -0.51), core_material)
	var head := BoxMesh.new()
	head.size = Vector3(0.42, 0.28, 0.36)
	_part(head, Vector3(0, 0.73, -0.04), bone, Vector3(-0.15, 0, 0))
	for side in [-1.0, 1.0]:
		var shoulder := BoxMesh.new()
		shoulder.size = Vector3(0.24, 0.72, 0.25)
		_part(shoulder, Vector3(side * 0.43, -0.08, 0.02), shell, Vector3(0, 0, side * -0.22))
		var blade := BoxMesh.new()
		blade.size = Vector3(0.12, 0.56, 0.16)
		_part(blade, Vector3(side * 0.56, -0.28, -0.04), bone, Vector3(0, 0, side * 0.3))
		var eye := SphereMesh.new()
		eye.radius = 0.065
		eye.height = 0.13
		_part(eye, Vector3(side * 0.12, 0.76, -0.23), core_material)
		var leg := BoxMesh.new()
		leg.size = Vector3(0.2, 0.68, 0.23)
		_part(leg, Vector3(side * 0.2, -0.82, 0.02), dark, Vector3(0.12, 0, side * 0.06))
	for i in range(4):
		var segment := SphereMesh.new()
		segment.radius = 0.11
		segment.height = 0.22
		_part(segment, Vector3(0, 0.38 - float(i) * 0.2, 0.35 + float(i) * 0.08), bone)

func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody3D
		return
	var offset := player.global_position - global_position
	var distance := offset.length()
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	elif distance > 1.45:
		var direction := offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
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
	health -= amount
	stagger_timer = 0.12
	core_material.emission = Color(1.0, 0.72, 0.42)
	var tween := create_tween()
	tween.tween_property(core_material, "emission", core_emission, 0.16)
	if health <= 0.0:
		is_defeated = true
		defeated.emit()
		queue_free()
